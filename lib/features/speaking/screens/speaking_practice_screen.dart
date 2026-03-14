import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/gemini_service.dart';
import '../../../core/services/smart_evaluator.dart';
import '../../../core/services/vosk_speech_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/lesson_model.dart';
import '../../auth/controllers/user_controller.dart';

class SpeakingPracticeScreen extends StatefulWidget {
  const SpeakingPracticeScreen({super.key});

  @override
  State<SpeakingPracticeScreen> createState() => _SpeakingPracticeScreenState();
}

class _SpeakingPracticeScreenState extends State<SpeakingPracticeScreen>
    with TickerProviderStateMixin {

  late LessonModel _lesson;
  final _userCtrl = UserController.to;
  final _gemini   = GeminiService.instance;
  final _speech   = SpeechService.instance;
  final _evaluator = SmartEvaluator.instance;

  // ─── Lesson state ──────────────────────────────────────────────────────────
  bool _loadingQuestions = true;
  List<LessonQuestion> _questions = [];
  int  _currentIndex = 0;
  int  _totalXp      = 0;
  int  _correctCount = 0;
  bool _lessonComplete = false;

  // ─── Recording state ───────────────────────────────────────────────────────
  bool   _isListening  = false;
  bool   _isEvaluating = false;
  String _partialText  = '';
  // Track if STT ever returned anything for the current attempt
  bool   _sttFailed    = false;

  // ─── Hint state ────────────────────────────────────────────────────────────
  bool _hintShown = false;

  // ─── Chat ──────────────────────────────────────────────────────────────────
  final List<_ChatMessage> _messages = [];
  final _scrollController = ScrollController();

  // ─── Wave ──────────────────────────────────────────────────────────────────
  List<double> _waveBars = List.filled(22, 0.15);
  Timer? _waveTimer;
  late AnimationController _waveCtrl;

  // ─── Stream subs ───────────────────────────────────────────────────────────
  StreamSubscription? _partialSub;
  StreamSubscription? _listeningSub;

  // ─── Init ──────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _lesson = Get.arguments as LessonModel;

    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );

    _partialSub = _speech.partialText.listen((text) {
      if (mounted) setState(() => _partialText = text);
    });

    _listeningSub = _speech.isListeningStream.listen((val) {
      if (mounted) {
        setState(() => _isListening = val);
        if (val) _startWave();
        else     _stopWave();
      }
    });

    _loadQuestions();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _waveTimer?.cancel();
    _partialSub?.cancel();
    _listeningSub?.cancel();
    _speech.cancelListening();
    _scrollController.dispose();
    super.dispose();
  }

  // ─── Wave ──────────────────────────────────────────────────────────────────

  void _startWave() {
    final rng = Random();
    _waveTimer = Timer.periodic(const Duration(milliseconds: 110), (_) {
      if (!mounted) return;
      setState(() {
        _waveBars = List.generate(22, (i) {
          final base = (i % 4 == 0) ? 0.9 : (i % 3 == 0 ? 0.6 : 0.35);
          return (base + rng.nextDouble() * 0.4).clamp(0.1, 1.0);
        });
      });
    });
  }

  void _stopWave() {
    _waveTimer?.cancel();
    if (mounted) setState(() => _waveBars = List.filled(22, 0.15));
  }

  // ─── Load questions ────────────────────────────────────────────────────────

  Future<void> _loadQuestions() async {
    final user = _userCtrl.user.value!;
    try {
      final data = await _gemini.generateLessonQuestions(
        lessonId:       _lesson.id,
        lessonTitle:    _lesson.title,
        lessonType:     _lesson.type,
        nativeLanguage: user.nativeLanguage,
        nativeLangCode: user.nativeLangCode,
        englishLevel:   user.englishLevel,
        occupation:     user.occupation,
        userType:       user.userType,
      );
      final rawQs = (data['questions'] as List?) ?? [];
      _questions = rawQs
          .map((q) => LessonQuestion.fromJson(q as Map<String, dynamic>))
          .toList();
      final intro = data['intro_message'] as String? ?? '';
      _addAiMessage(intro, isIntro: true);
    } catch (_) {
      _addAiMessage(
        'Chalo shuru karte hain! 🎯\nMain aapko Hindi sentences dunga — '
            'aapko unhe English mein bolna hai.',
        isIntro: true,
      );
    } finally {
      if (mounted) {
        setState(() => _loadingQuestions = false);
        await Future.delayed(const Duration(milliseconds: 600));
        _postCurrentQuestion();
      }
    }
  }

  // ─── Question helpers ──────────────────────────────────────────────────────

  void _postCurrentQuestion() {
    if (_currentIndex >= _questions.length) {
      _completeLesson();
      return;
    }
    _hintShown = false;
    final q = _questions[_currentIndex];
    final num = _currentIndex + 1;
    final total = _questions.length;

    _addAiMessage(
      '📝 Sawaal $num/$total\n\n'
          '${q.sourceText}\n\n'
          'ऊपर दिया sentence English में बोलो 🎤',
      questionId: q.id,
    );

    // Speak the Hindi sentence so user hears it clearly
    Future.delayed(const Duration(milliseconds: 400), () {
      _speech.speak(q.sourceText, isHindi: true);
    });
  }

  void _showHint() {
    if (_currentIndex >= _questions.length) return;
    final q = _questions[_currentIndex];
    setState(() => _hintShown = true);

    // Show correct answer + grammar tip as hint
    final hintMsg =
        '💡 Hint:\n\nSahi jawab: "${q.correctAnswer}"\n\n'
        '📖 ${q.grammarTip.isNotEmpty ? q.grammarTip : "Dhyan se bolein!"}';
    _addAiMessage(hintMsg);
    _speech.speak('The correct answer is: ${q.correctAnswer}');
  }

  void _addAiMessage(String text, {bool isIntro = false, int? questionId}) {
    setState(() {
      _messages.add(_ChatMessage(
        text: text,
        isUser: false,
        isIntro: isIntro,
        questionId: questionId,
      ));
    });
    _scrollToBottom();
  }

  void _addUserMessage(String text, {EvaluationResult? result}) {
    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true, evalResult: result));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ─── Recording ─────────────────────────────────────────────────────────────

  Future<void> _startListening() async {
    if (_isEvaluating || _lessonComplete) return;
    setState(() {
      _partialText = '';
      _sttFailed   = false;
    });

    if (!_speech.modelReady) {
      _addAiMessage('🔄 Microphone taiyaar ho raha hai...');
      await _speech.initModel();
    }

    final resultFuture = _speech.startListening(localeId: 'en_IN');

    resultFuture.then((voskResult) {
      if (!mounted) return;
      if (voskResult.text.isNotEmpty) {
        _submitAnswer(voskResult);
      } else {
        // STT returned nothing — show helpful Hindi message
        setState(() => _sttFailed = true);
        _addAiMessage(
          '🎧 Kuch sunai nahi diya.\n\n'
              'Kripya:\n'
              '• Microphone ke paas bolein\n'
              '• Clearly aur thoda slowly bolein\n'
              '• Phir se try karein 🔁',
        );
        _speech.speak(
          'Mujhe kuch sunai nahi diya. Microphone ke paas clearly bolein.',
          isHindi: true,
        );
      }
    });
  }

  Future<void> _stopListening() async {
    await _speech.stopListening();
  }

  Future<void> _cancelListening() async {
    await _speech.cancelListening();
    setState(() {
      _isListening = false;
      _partialText = '';
    });
  }

  // ─── Evaluation ────────────────────────────────────────────────────────────

  Future<void> _submitAnswer(VoskResult voskResult) async {
    if (_isEvaluating || _currentIndex >= _questions.length) return;

    final q    = _questions[_currentIndex];
    final user = _userCtrl.user.value!;

    setState(() {
      _isEvaluating = true;
      _partialText  = '';
    });

    // Show what user said
    _addUserMessage(
      voskResult.text.isEmpty ? '(kuch detect nahi hua)' : voskResult.text,
    );

    // ── Evaluate ────────────────────────────────────────────────────────────
    final result = await _evaluator.evaluate(
      voskResult:          voskResult,
      correctAnswer:       q.correctAnswer,
      alternativeAnswers:  q.alternativeAnswers,
      sourceQuestion:      q.sourceText,
      nativeLanguage:      user.nativeLanguage,
      nativeLangCode:      user.nativeLangCode,
      englishLevel:        user.englishLevel,
    );

    // ── XP ──────────────────────────────────────────────────────────────────
    if (result.isCorrect) {
      _correctCount++;
      _totalXp += q.xp;
    } else if (result.isPartial) {
      _totalXp += (q.xp * result.score ~/ 100);
    }

    // ── Build feedback in Hindi ─────────────────────────────────────────────
    final buf = StringBuffer();

    if (result.isCorrect) {
      buf.writeln(result.feedbackMessage);
      buf.writeln('\n✅ Bilkul sahi! Bahut acha! 🎉');
    } else if (result.isPartial) {
      buf.writeln(result.feedbackMessage);
      if (result.correctedSentence.isNotEmpty) {
        buf.writeln('\n📝 Sahi tarika:\n"${result.correctedSentence}"');
      }
      if (result.explanation.isNotEmpty) {
        buf.writeln('\n💡 Samajhiye: ${result.explanation}');
      }
    } else if (result.tier == EvalTier.unclear) {
      buf.writeln('🎧 Clearly sunai nahi diya.\nEk baar aur bolne ki koshish karein!');
    } else {
      // Wrong answer — show correction clearly
      buf.writeln(result.feedbackMessage);
      if (result.correctedSentence.isNotEmpty) {
        buf.writeln('\n❌ Aapne kaha: "${voskResult.text}"');
        buf.writeln('✅ Sahi jawab: "${result.correctedSentence}"');
      }
      if (result.explanation.isNotEmpty) {
        buf.writeln('\n📖 Kyun? ${result.explanation}');
      }
    }

    buf.write('\n${result.encouragement}');

    _addAiMessage(buf.toString());

    // Speak feedback in Hindi + speak correct answer in English
    _speech.speak(result.feedbackMessage, isHindi: true);
    if (!result.isCorrect && result.correctedSentence.isNotEmpty) {
      await Future.delayed(const Duration(seconds: 2));
      _speech.speak('The correct answer is: ${result.correctedSentence}');
    }

    setState(() {
      _isEvaluating = false;
      // Unclear = retry same question; everything else = advance
      if (result.tier != EvalTier.unclear) {
        _currentIndex++;
      }
    });

    // Wait then auto-post next question
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) _postCurrentQuestion();
  }

  // ─── Lesson complete ───────────────────────────────────────────────────────

  void _completeLesson() {
    setState(() => _lessonComplete = true);
    final score = _questions.isEmpty
        ? 0
        : (_correctCount * 100 ~/ _questions.length);
    _userCtrl.markLessonComplete(_lesson.id, score, _totalXp);

    final msg =
        '🎉 Shandaar! Aapne lesson poora kar liya!\n\n'
        'Score: $_correctCount/${_questions.length} sahi jawab\n'
        'XP: +$_totalXp ⚡\n\n'
        'Aap bahut acha kar rahe ho! Keep it up! 🚀';
    _addAiMessage(msg);
    _speech.speak(
      'Congratulations! You completed the lesson. Bahut acha kiya!',
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            if (_loadingQuestions) const _LoadingBar(),
            Expanded(child: _buildChat()),
            _buildInput(),
          ],
        ),
      ),
    );
  }

  // ─── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    final total     = _questions.isEmpty ? 10 : _questions.length;
    final remaining = (total - _currentIndex).clamp(0, total);
    final progress  = _questions.isEmpty ? 0.0 : _currentIndex / total;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Get.back(),
                child: const Icon(Icons.close, color: AppTheme.textSecondary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(50),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppTheme.bgCard,
                    valueColor: const AlwaysStoppedAnimation(AppTheme.accentGreen),
                    minHeight: 10,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$remaining बचे',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'SPEAKING PRACTICE • माइक दबाओ और बोलो',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Chat ──────────────────────────────────────────────────────────────────

  Widget _buildChat() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(14),
      itemCount: _messages.length + (_isEvaluating ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == _messages.length) return const _TypingDots();
        final msg = _messages[i];
        return _ChatBubble(
          message: msg,
          onPlay: () => _speech.speak(msg.text, isHindi: !msg.isUser),
        ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.1, end: 0);
      },
    );
  }

  // ─── Input bar ─────────────────────────────────────────────────────────────

  Widget _buildInput() {
    if (_lessonComplete) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => Get.back(),
            icon: const Text('🏠'),
            label: const Text('Home par wapas jao'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Partial text preview while listening
          if (_isListening && _partialText.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppTheme.accentPurple.withOpacity(0.4)),
              ),
              child: Text(
                _partialText,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          _isListening ? _buildActiveInput() : _buildIdleRow(),
        ],
      ),
    );
  }

  /// Idle state: Hint button + Mic button
  Widget _buildIdleRow() {
    final canTap = !_loadingQuestions && !_isEvaluating;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Hint button
        if (!_hintShown && !_lessonComplete && !_loadingQuestions)
          GestureDetector(
            onTap: canTap ? _showHint : null,
            child: Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.only(right: 20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.bgCard,
                border: Border.all(
                  color: canTap
                      ? AppTheme.accentOrange.withOpacity(0.7)
                      : AppTheme.borderColor,
                ),
              ),
              child: Center(
                child: Text(
                  '💡',
                  style: TextStyle(
                    fontSize: 22,
                    color: canTap ? null : AppTheme.textMuted,
                  ),
                ),
              ),
            ),
          ),

        // Mic button
        GestureDetector(
          onTap: canTap ? _startListening : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: canTap ? AppTheme.purpleGradient : null,
              color: canTap ? null : AppTheme.bgCard,
              boxShadow: canTap
                  ? [
                BoxShadow(
                  color: AppTheme.accentPurple.withOpacity(0.45),
                  blurRadius: 22,
                  spreadRadius: 4,
                )
              ]
                  : [],
            ),
            child: Icon(
              Icons.mic,
              color: canTap ? Colors.white : AppTheme.textMuted,
              size: 34,
            ),
          ),
        )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(duration: 2600.ms, color: Colors.white10),

        // Spacer to balance hint button
        if (!_hintShown && !_lessonComplete && !_loadingQuestions)
          const SizedBox(width: 72),
      ],
    );
  }

  /// Active recording state
  Widget _buildActiveInput() {
    return Row(
      children: [
        // Cancel
        GestureDetector(
          onTap: _cancelListening,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: const Icon(Icons.delete_outline,
                color: AppTheme.textSecondary, size: 22),
          ),
        ),
        const SizedBox(width: 10),
        // Waveform / partial text
        Expanded(
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(24),
              border:
              Border.all(color: AppTheme.accentPurple.withOpacity(0.4)),
            ),
            child: _partialText.isEmpty
                ? _buildWaveform()
                : Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  _partialText,
                  style: const TextStyle(
                      color: AppTheme.textPrimary, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Done
        GestureDetector(
          onTap: _stopListening,
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.purpleGradient,
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 24),
          ),
        ),
      ],
    );
  }

  Widget _buildWaveform() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: _waveBars
          .map((h) => AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: 3,
        height: (44 * h).clamp(4.0, 44.0),
        margin: const EdgeInsets.symmetric(horizontal: 1.2),
        decoration: BoxDecoration(
          color: AppTheme.accentPurple,
          borderRadius: BorderRadius.circular(2),
        ),
      ))
          .toList(),
    );
  }
}

// ─── Data model ───────────────────────────────────────────────────────────────

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool isIntro;
  final int? questionId;
  final EvaluationResult? evalResult;

  _ChatMessage({
    required this.text,
    required this.isUser,
    this.isIntro    = false,
    this.questionId,
    this.evalResult,
  });
}

// ─── Chat bubble ──────────────────────────────────────────────────────────────

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  final VoidCallback onPlay;
  const _ChatBubble({required this.message, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 60, bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: AppTheme.bgCardLight,
            borderRadius: const BorderRadius.only(
              topLeft:     Radius.circular(18),
              topRight:    Radius.circular(18),
              bottomLeft:  Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(message.text,
              style: const TextStyle(
                  color: AppTheme.textPrimary, fontSize: 15)),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.purpleGradient,
          ),
          child:
          const Center(child: Text('🤖', style: TextStyle(fontSize: 18))),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 40, bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: const BorderRadius.only(
                topLeft:     Radius.circular(4),
                topRight:    Radius.circular(18),
                bottomLeft:  Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onPlay,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.bgCardLight,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up,
                            color: AppTheme.accentCyan, size: 15),
                        SizedBox(width: 5),
                        Text('PLAY',
                            style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message.text,
                  style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      height: 1.5),
                ),
                if (message.isIntro) ...[
                  const Divider(color: AppTheme.borderColor, height: 20),
                  Center(
                    child: Text(
                      'चलो शुरू करते हैं! 🚀',
                      style: TextStyle(
                        color: AppTheme.accentPurple,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Tiny widgets ─────────────────────────────────────────────────────────────

class _TypingDots extends StatelessWidget {
  const _TypingDots();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.purpleGradient,
          ),
          child: const Center(
              child: Text('🤖', style: TextStyle(fontSize: 18))),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              3,
                  (i) => Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.accentPurple,
                ),
              )
                  .animate(onPlay: (c) => c.repeat())
                  .fadeIn(delay: Duration(milliseconds: i * 200))
                  .then()
                  .fadeOut(),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                color: AppTheme.accentPurple, strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            'Nova aapka lesson taiyaar kar raha hai...',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}