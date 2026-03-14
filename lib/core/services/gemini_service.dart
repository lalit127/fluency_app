import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';
import 'cache_service.dart';

class GeminiService {
  static GeminiService? _instance;
  static GeminiService get instance => _instance ??= GeminiService._();

  final CacheService _cache = CacheService.instance;
  late final Dio _dio;

  static const _base =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const _model = 'gemini-2.5-flash-lite';
  static const _maxRetries = 2;

  GeminiService._() {
    _dio = Dio(BaseOptions(
      baseUrl: _base,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'Content-Type': 'application/json'},
    ));
  }

  // ─── Core generate ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _generate(String prompt,
      {double temp = 0.7}) async {
    int attempt = 0;
    while (attempt <= _maxRetries) {
      try {
        final resp = await _dio.post(
          '/$_model:generateContent?key=${AppConstants.geminiApiKey}',
          data: {
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ],
                'role': 'user'
              }
            ],
            'generationConfig': {
              'temperature': temp,
              'topP': 0.95,
              'maxOutputTokens': 2048,
              'responseMimeType': 'application/json',
            },
          },
        );
        final text = resp.data['candidates']?[0]?['content']?['parts']?[0]
            ?['text'] as String?;
        if (text == null) return null;
        return _parseJson(text);
      } on DioException catch (e) {
        if (e.response?.statusCode == 429 && attempt < _maxRetries) {
          await Future.delayed(Duration(seconds: 30 * (attempt + 1)));
          attempt++;
          continue;
        }
        final msg = _extractError(e);
        debugPrint('[GeminiService] Error: $msg');
        return null;
      }
    }
    return null;
  }

  Map<String, dynamic>? _parseJson(String text) {
    var t = text.trim();
    if (t.startsWith('```')) {
      t = t
          .replaceAll(RegExp(r'^```[a-z]*\n?'), '')
          .replaceAll('```', '')
          .trim();
    }
    try {
      return json.decode(t) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[GeminiService] JSON parse error: $e');
      return null;
    }
  }

  String _extractError(DioException e) {
    if (e.response != null) {
      final d = e.response!.data;
      if (d is Map) {
        final msg = (d['error'] as Map?)?['message']?.toString();
        if (msg != null) return msg;
        return 'HTTP ${e.response!.statusCode}';
      }
    }
    return e.message ?? 'Network error';
  }

  // ─── Lesson Questions (with caching) ─────────────────────────────────────

  Future<Map<String, dynamic>> generateLessonQuestions({
    required String lessonId,
    required String lessonTitle,
    required String lessonType,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
    required String occupation,
    String userType = 'adult',
  }) async {
    final cacheKey = _cache.buildCacheKey(
      lessonId: lessonId,
      languageCode: nativeLangCode,
      englishLevel: englishLevel,
      occupation: occupation,
      userType: userType,
    );

    final cached = await _cache.getCachedContent(cacheKey);
    if (cached != null) return cached;

    final prompt = _buildLessonPrompt(
      lessonTitle: lessonTitle,
      lessonType: lessonType,
      nativeLanguage: nativeLanguage,
      nativeLangCode: nativeLangCode,
      englishLevel: englishLevel,
      occupation: occupation,
      userType: userType,
    );

    try {
      final data = await _generate(prompt, temp: 0.7);
      if (data != null) {
        await _cache.setCachedContent(cacheKey, data);
        return data;
      }
    } catch (e) {
      debugPrint('[GeminiService] generateLessonQuestions error: $e');
    }
    return _fallbackLessonContent(lessonTitle, nativeLanguage, englishLevel);
  }

  String _buildLessonPrompt({
    required String lessonTitle,
    required String lessonType,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
    required String occupation,
    required String userType,
  }) {
    final occupationContext = occupation == 'Job Seeker'
        ? 'Use examples related to job interviews and workplace.'
        : occupation == 'College'
            ? 'Use examples related to college life and academics.'
            : occupation == 'Work'
                ? 'Use examples related to professional work environments.'
                : 'Use common everyday examples.';

    return '''
You are an English teacher creating a speaking practice lesson for an Indian learner.

Student Profile:
- Native language: $nativeLanguage ($nativeLangCode)
- English level: $englishLevel
- Occupation: $occupation
- User type: $userType
- Lesson: $lessonTitle
- Lesson type: $lessonType

$occupationContext

Generate 10 translation questions where the student must translate from $nativeLanguage to English.

Rules:
1. Write the source sentence in $nativeLanguage script (Devanagari for Hindi, Tamil script, etc.)
2. Include the correct English answer
3. Include a brief grammar tip in $nativeLanguage
4. Match difficulty to $englishLevel level
5. Mix Hindi/English words naturally (Hinglish style for engagement)

Return ONLY valid JSON (no markdown, no explanation):
{
  "lesson_title": "$lessonTitle",
  "intro_message": "Greeting message in $nativeLanguage mixed with English, warm and encouraging, max 2 lines",
  "total_questions": 10,
  "questions": [
    {
      "id": 1,
      "source_text": "Sentence in $nativeLanguage",
      "correct_answer": "Correct English translation",
      "alternative_answers": ["Other acceptable English versions"],
      "grammar_tip": "Brief explanation in $nativeLanguage",
      "xp": 10
    }
  ]
}
''';
  }

  // ─── Evaluate Answer ──────────────────────────────────────────────────────

  Future<Map<String, dynamic>> evaluateAnswer({
    required String question,
    required String correctAnswer,
    required String userAnswer,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
  }) async {
    final prompt = '''
You are an encouraging English speaking coach.

Question (in $nativeLanguage): "$question"
Correct English answer: "$correctAnswer"
Student said: "$userAnswer"

Evaluate the student's answer. Be kind and encouraging.

Return ONLY valid JSON:
{
  "is_correct": true/false,
  "is_partial": true/false,
  "score": 0-100,
  "feedback_message": "Feedback in mixed $nativeLanguage/English (Hinglish style), 1-2 lines, warm and encouraging",
  "corrected_sentence": "The grammatically correct version if wrong, else same as correct_answer",
  "error_type": "grammar/preposition/tense/pronunciation/none",
  "explanation": "Brief grammar explanation in $nativeLanguage if there is an error",
  "encouragement": "Short motivating phrase in mixed style"
}
''';

    try {
      final data = await _generate(prompt, temp: 0.3);
      if (data != null) return data;
    } catch (e) {
      debugPrint('[GeminiService] evaluateAnswer error: $e');
    }
    return {
      'is_correct':
          userAnswer.toLowerCase().trim() == correctAnswer.toLowerCase().trim(),
      'is_partial': false,
      'score': 50,
      'feedback_message': 'Keep trying! You\'re doing great.',
      'corrected_sentence': correctAnswer,
      'error_type': 'none',
      'explanation': '',
      'encouragement': 'Bahut acha! Keep it up! 🌟',
    };
  }

  // ─── Nova AI Chat ─────────────────────────────────────────────────────────

  Future<String> novaChat({
    required List<Map<String, String>> conversationHistory,
    required String userMessage,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
    required String scenario,
    required String occupation,
  }) async {
    final hist = conversationHistory
        .map((m) => '${m['role']?.toUpperCase()}: ${m['content']}')
        .join('\n');

    final prompt = '''
You are Nova, a friendly AI English tutor for Indian learners.
Native language: $nativeLanguage | Level: $englishLevel | Scenario: $scenario | Occupation: $occupation

Be warm, encouraging, patient. Use mixed $nativeLanguage/English (Hinglish style).
Correct mistakes gently. Keep responses 2-4 sentences max.

Conversation so far:
$hist

User: $userMessage

Reply as Nova. Return ONLY valid JSON:
{"reply": "Nova reply here"}
''';

    try {
      final data = await _generate(prompt, temp: 0.8);
      return data?['reply'] as String? ??
          'Koi problem ho gayi. Please try again!';
    } catch (e) {
      return 'Network issue. Please check your connection.';
    }
  }

  // ─── Onboarding Greeting ──────────────────────────────────────────────────

  Future<String> getOnboardingGreeting({
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
    required String occupation,
    required String userName,
  }) async {
    final cacheKey =
        'onboarding_${nativeLangCode}_${englishLevel}_$occupation'.toLowerCase();
    final cached = await _cache.getCachedContent(cacheKey);
    if (cached != null) return cached['greeting'] as String;

    final prompt = '''
Generate a warm, encouraging greeting from AI tutor Nova for an Indian English learner.

Profile: Name: $userName | Native: $nativeLanguage | Level: $englishLevel | Occupation: $occupation

Write in mixed $nativeLanguage/English style. Max 3 sentences. Be warm and motivating.
No asterisks or markdown.

Return ONLY valid JSON:
{"greeting": "Your greeting message here"}
''';

    try {
      final data = await _generate(prompt, temp: 0.8);
      if (data != null) {
        await _cache.setCachedContent(cacheKey, data);
        return data['greeting'] as String? ??
            'Namaste! Main Nova hoon, aapka personal English coach. Aaj se hum saath milke aapki English fluency improve karenge! 🌟';
      }
    } catch (e) {
      debugPrint('[GeminiService] getOnboardingGreeting error: $e');
    }
    return 'Namaste! Main Nova hoon, aapka personal English coach. Aaj se hum saath milke aapki English fluency improve karenge! 🌟';
  }

  // ─── Fallback ─────────────────────────────────────────────────────────────

  Map<String, dynamic> _fallbackLessonContent(
      String title, String language, String level) {
    return {
      'lesson_title': title,
      'intro_message':
          'Chalo shuru karte hain! Main aapko 10 sentences dene wala hoon jo aapko English mein bolne hain.',
      'total_questions': 10,
      'questions': [
        {
          'id': 1,
          'source_text': 'वह सोमवार को आएगा।',
          'correct_answer': 'He will come on Monday.',
          'alternative_answers': ['He is coming on Monday.'],
          'grammar_tip': '"On" use hota hai specific days ke liye.',
          'xp': 10,
        },
        {
          'id': 2,
          'source_text': 'मैं कल स्कूल जाऊंगी।',
          'correct_answer': 'I will go to school tomorrow.',
          'alternative_answers': ['I am going to school tomorrow.'],
          'grammar_tip': 'Future tense mein "will + verb" use hota hai.',
          'xp': 10,
        },
        {
          'id': 3,
          'source_text': 'वह अभी खाना खा रही है।',
          'correct_answer': 'She is eating food right now.',
          'alternative_answers': ['She is having food now.'],
          'grammar_tip': 'Present continuous: is/am/are + verb+ing.',
          'xp': 10,
        },
        {
          'id': 4,
          'source_text': 'मैंने कल किताब पढ़ी।',
          'correct_answer': 'I read a book yesterday.',
          'alternative_answers': ['I finished reading a book yesterday.'],
          'grammar_tip': 'Simple past mein verb ka second form use hota hai.',
          'xp': 10,
        },
        {
          'id': 5,
          'source_text': 'वे हर रोज़ exercise करते हैं।',
          'correct_answer': 'They exercise every day.',
          'alternative_answers': ['They do exercise every day.'],
          'grammar_tip': 'Simple present mein routine activities.',
          'xp': 10,
        },
        {
          'id': 6,
          'source_text': 'क्या आप चाय पीना पसंद करते हैं?',
          'correct_answer': 'Do you like to drink tea?',
          'alternative_answers': ['Do you like drinking tea?'],
          'grammar_tip': 'Questions mein "do/does" se shuru hote hain.',
          'xp': 10,
        },
        {
          'id': 7,
          'source_text': 'मेरा घर school के पास है।',
          'correct_answer': 'My house is near the school.',
          'alternative_answers': ['My home is close to school.'],
          'grammar_tip': 'Place prepositions: near, close to, next to.',
          'xp': 10,
        },
        {
          'id': 8,
          'source_text': 'वह बहुत तेज़ दौड़ सकता है।',
          'correct_answer': 'He can run very fast.',
          'alternative_answers': ['He is able to run very fast.'],
          'grammar_tip': 'Ability ke liye "can" use hota hai.',
          'xp': 10,
        },
        {
          'id': 9,
          'source_text': 'हम कल meeting में मिलेंगे।',
          'correct_answer': 'We will meet in the meeting tomorrow.',
          'alternative_answers': ['We are meeting tomorrow.'],
          'grammar_tip': 'Future plans ke liye "will" ya "going to".',
          'xp': 10,
        },
        {
          'id': 10,
          'source_text': 'मुझे पानी चाहिए।',
          'correct_answer': 'I need water.',
          'alternative_answers': ['I want water.', 'Can I have some water?'],
          'grammar_tip': 'Need is more urgent than want.',
          'xp': 10,
        },
      ],
    };
  }
}
