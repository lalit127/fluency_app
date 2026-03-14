import '../services/speech_service.dart';
import '../services/gemini_service.dart';

// ─── Result types ─────────────────────────────────────────────────────────────

enum EvalTier {
  exact,        // 100% match, no API call
  localCorrect, // minor variation, handled locally, no API call
  localPartial, // small missing word, handled locally, no API call
  unclear,      // confidence too low, ask to repeat, no API call
  gemini,       // needs AI — grammar error, wrong tense, etc.
}

class EvaluationResult {
  final EvalTier tier;
  final bool isCorrect;
  final bool isPartial;
  final int score;             // 0–100
  final String feedbackMessage;
  final String correctedSentence;
  final String explanation;
  final String encouragement;
  final bool calledGemini;     // for analytics / cost tracking

  const EvaluationResult({
    required this.tier,
    required this.isCorrect,
    required this.isPartial,
    required this.score,
    required this.feedbackMessage,
    required this.correctedSentence,
    required this.explanation,
    required this.encouragement,
    required this.calledGemini,
  });
}

// ─── SmartEvaluator ──────────────────────────────────────────────────────────

class SmartEvaluator {
  static SmartEvaluator? _instance;
  final _gemini = GeminiService.instance;

  SmartEvaluator._();
  static SmartEvaluator get instance {
    _instance ??= SmartEvaluator._();
    return _instance!;
  }

  // Words that are commonly missed by Indian learners but are "minor"
  // Missing these → partial credit, no harsh penalty, no API call
  static const Set<String> _minorWords = {
    'a', 'an', 'the',
    'on', 'in', 'at', 'to', 'for', 'of', 'by', 'with', 'from',
    'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'do', 'does', 'did',
    'will', 'would', 'can', 'could', 'should', 'may', 'might',
    'have', 'has', 'had',
    'it', 'its',
  };

  // Words that are CRITICAL — missing these is a real grammar error
  static const Set<String> _criticalWords = {
    'not', 'never', 'no',    // negation
    'he', 'she', 'they', 'we', 'i', 'you',  // subject
    'going', 'coming', 'playing',  // -ing forms
  };

  /// Main entry point. Returns an EvaluationResult.
  /// Calls Gemini only when truly necessary.
  Future<EvaluationResult> evaluate({
    required VoskResult voskResult,
    required String correctAnswer,
    required List<String> alternativeAnswers,
    required String sourceQuestion,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
  }) async {

    // ── Tier 0: Unclear speech ────────────────────────────────────────────────
    if (voskResult.isUnclear) {
      return const EvaluationResult(
        tier: EvalTier.unclear,
        isCorrect: false,
        isPartial: false,
        score: 0,
        feedbackMessage: 'Thoda aur clearly boliye, mujhe samajh nahi aaya 🎧',
        correctedSentence: '',
        explanation: 'Microphone ke paas boliye aur thoda slowly speak karein.',
        encouragement: 'Ek baar aur try karein! Aap kar sakte ho 💪',
        calledGemini: false,
      );
    }

    final spoken = _normalize(voskResult.text);
    final correct = _normalize(correctAnswer);
    final alts = alternativeAnswers.map(_normalize).toList();

    // ── Tier 1: Exact match ────────────────────────────────────────────────────
    if (spoken == correct || alts.contains(spoken)) {
      return EvaluationResult(
        tier: EvalTier.exact,
        isCorrect: true,
        isPartial: false,
        score: 100,
        feedbackMessage: _randomCorrectMessage(),
        correctedSentence: correctAnswer,
        explanation: '',
        encouragement: _randomEncouragement(),
        calledGemini: false,
      );
    }

    // ── Tier 2: Fuzzy local checks ────────────────────────────────────────────
    final localResult = _tryLocalEvaluation(
      spoken: spoken,
      correct: correct,
      correctAnswer: correctAnswer,
      voskWords: voskResult.words,
    );
    if (localResult != null) return localResult;

    // ── Tier 3: Gemini (only complex grammar / tense / wrong words) ───────────
    return await _callGemini(
      voskResult: voskResult,
      sourceQuestion: sourceQuestion,
      correctAnswer: correctAnswer,
      nativeLanguage: nativeLanguage,
      nativeLangCode: nativeLangCode,
      englishLevel: englishLevel,
    );
  }

  // ─── Local evaluation logic ────────────────────────────────────────────────

  EvaluationResult? _tryLocalEvaluation({
    required String spoken,
    required String correct,
    required String correctAnswer,
    required List<WordResult> voskWords,
  }) {
    final spokenWords = spoken.split(' ').where((w) => w.isNotEmpty).toList();
    final correctWords = correct.split(' ').where((w) => w.isNotEmpty).toList();

    // Find which correct words are missing from spoken
    final missingFromSpoken = <String>[];
    final extraInSpoken = <String>[];

    for (final w in correctWords) {
      if (!spokenWords.contains(w)) missingFromSpoken.add(w);
    }
    for (final w in spokenWords) {
      if (!correctWords.contains(w)) extraInSpoken.add(w);
    }

    // All words present, just different order — common for Indian learners
    if (missingFromSpoken.isEmpty && extraInSpoken.isEmpty) {
      return EvaluationResult(
        tier: EvalTier.localCorrect,
        isCorrect: true,
        isPartial: false,
        score: 95,
        feedbackMessage: 'Sahi hai! Bilkul correct! 🎉',
        correctedSentence: correctAnswer,
        explanation: '',
        encouragement: _randomEncouragement(),
        calledGemini: false,
      );
    }

    // Only minor words missing (articles, prepositions) — 1-2 max
    final missingMinor =
        missingFromSpoken.where((w) => _minorWords.contains(w)).toList();
    final missingCritical =
        missingFromSpoken.where((w) => !_minorWords.contains(w)).toList();
    final hasCriticalMissing = missingFromSpoken
        .any((w) => _criticalWords.contains(w));

    // No critical words missing, only 1-2 minor words
    if (missingCritical.isEmpty &&
        !hasCriticalMissing &&
        missingMinor.length <= 2 &&
        extraInSpoken.isEmpty) {
      final missingList = missingMinor.map((w) => '"$w"').join(', ');
      return EvaluationResult(
        tier: EvalTier.localPartial,
        isCorrect: false,
        isPartial: true,
        score: 80,
        feedbackMessage:
            'Almost perfect! Sirf $missingList word missing tha.',
        correctedSentence: correctAnswer,
        explanation:
            '"${missingMinor.first}" ek important preposition/article hai. '
            'Correct: "$correctAnswer"',
        encouragement: 'Bahut kareeb! Next time zaroor sahi hoga! 🌟',
        calledGemini: false,
      );
    }

    // Check word-level confidence: if a key word has low confidence,
    // it may be a pronunciation issue vs wrong word — send to Gemini
    final lowConfidenceWords = voskWords
        .where((w) =>
            w.confidence < 0.6 &&
            correctWords.contains(w.word))
        .toList();

    // Word was likely said but Vosk misheard it (low conf on correct word)
    if (lowConfidenceWords.isNotEmpty &&
        missingCritical.length <= 1 &&
        extraInSpoken.length <= 1) {
      // Likely a pronunciation issue, not grammar — partial credit
      return EvaluationResult(
        tier: EvalTier.localPartial,
        isCorrect: false,
        isPartial: true,
        score: 70,
        feedbackMessage:
            'Sentence almost sahi tha! Pronunciation thodi improve karein.',
        correctedSentence: correctAnswer,
        explanation:
            'Correct sentence: "$correctAnswer"\nThoda clearly bolein.',
        encouragement: 'Practice se perfect hoga! 🎤',
        calledGemini: false,
      );
    }

    // Everything else goes to Gemini
    return null;
  }

  // ─── Gemini fallback ───────────────────────────────────────────────────────

  Future<EvaluationResult> _callGemini({
    required VoskResult voskResult,
    required String sourceQuestion,
    required String correctAnswer,
    required String nativeLanguage,
    required String nativeLangCode,
    required String englishLevel,
  }) async {
    try {
      final raw = await _gemini.evaluateAnswer(
        question: sourceQuestion,
        correctAnswer: correctAnswer,
        userAnswer: voskResult.text,
        nativeLanguage: nativeLanguage,
        nativeLangCode: nativeLangCode,
        englishLevel: englishLevel,
      );

      return EvaluationResult(
        tier: EvalTier.gemini,
        isCorrect: raw['is_correct'] == true,
        isPartial: raw['is_partial'] == true,
        score: (raw['score'] as num?)?.toInt() ?? 0,
        feedbackMessage: raw['feedback_message'] as String? ?? '',
        correctedSentence: raw['corrected_sentence'] as String? ?? correctAnswer,
        explanation: raw['explanation'] as String? ?? '',
        encouragement: raw['encouragement'] as String? ?? 'Keep going! 💪',
        calledGemini: true,
      );
    } catch (e) {
      return EvaluationResult(
        tier: EvalTier.gemini,
        isCorrect: false,
        isPartial: false,
        score: 0,
        feedbackMessage: 'Network issue. Please try again.',
        correctedSentence: correctAnswer,
        explanation: '',
        encouragement: 'Dobara try karein! 🔄',
        calledGemini: true,
      );
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  /// Normalize: lowercase, strip punctuation, collapse whitespace
  String _normalize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r"[.,!?;:'\(\)\-]"), '')
        .replaceAll('"', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _randomCorrectMessage() {
    const msgs = [
      'Bilkul sahi! Perfect! 🎉',
      'Excellent! Ekdum correct! ✅',
      'Wah! Bahut acha! 🌟',
      'Perfect answer! Keep it up! 🔥',
      'Sahi jawab! You nailed it! 💯',
    ];
    msgs.shuffle();
    return msgs.first;
  }

  String _randomEncouragement() {
    const msgs = [
      'Keep it up! 🚀',
      'You\'re doing great! 💪',
      'Bahut acha progress! ⚡',
      'Amazing! Chalo aage badhte hain! 🌟',
      'Superb! Next question! 🎯',
    ];
    msgs.shuffle();
    return msgs.first;
  }
}
