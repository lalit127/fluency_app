import 'package:fluency_app/core/services/gemini_service.dart';
import 'package:fluency_app/core/theme/app_theme.dart';
import 'package:fluency_app/features/auth/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/vosk_speech_service.dart';
import 'nova_live_call_screen.dart';

class NovaAiScreen extends StatefulWidget {
  const NovaAiScreen({super.key});

  @override
  State<NovaAiScreen> createState() => _NovaAiScreenState();
}

class _NovaAiScreenState extends State<NovaAiScreen> {
  final _gemini = GeminiService.instance;
  final _speech = SpeechService.instance;
  final _userCtrl = UserController.to;

  String? _selectedScenario;
  final List<Map<String, String>> _history = [];
  final List<_NovaMessage> _messages = [];
  bool _isListening = false;
  bool _isThinking = false;
  String _recognizedText = '';
  final _scrollController = ScrollController();
  final _textController = TextEditingController();
  bool _showScenarios = true;

  @override
  void initState() {
    super.initState();
    // FIX 1: isListening is a bool getter, not a stream — use isListeningStream
    _speech.isListeningStream.listen((val) {
      if (mounted) setState(() => _isListening = val);
    });
    // FIX 2: Subscribe to partial text stream for live preview while speaking
    _speech.partialText.listen((text) {
      if (mounted) setState(() => _recognizedText = text);
    });
  }

  @override
  void dispose() {
    _speech.stopListening();
    _textController.dispose();
    super.dispose();
  }

  void _selectScenario(String scenarioId, String scenarioTitle) {
    Get.dialog(
      Dialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                scenarioTitle,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose practice mode',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () {
                  Get.back();
                  Get.to(() => NovaLiveCallScreen(
                    scenario: scenarioId,
                    scenarioTitle: scenarioTitle,
                  ));
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: AppTheme.purpleGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Text('🎙️', style: TextStyle(fontSize: 28)),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Live Voice Call',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Real-time AI conversation',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  Get.back();
                  setState(() {
                    _selectedScenario = scenarioId;
                    _showScenarios = false;
                  });
                  _addNovaMessage(
                    'Namaste! Let\'s practice "$scenarioTitle". Aap freely baat kar sakte ho — English mein ya Hindi mein. Main aapki help karunga! 😊',
                    isGreeting: true,
                  );
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.bgCardLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: const Row(
                    children: [
                      Text('💬', style: TextStyle(fontSize: 28)),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Text Chat',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Type your responses',
                            style: TextStyle(
                                color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addNovaMessage(String text, {bool isGreeting = false}) {
    setState(() {
      _messages.add(_NovaMessage(text: text, isUser: false));
      _history.add({'role': 'assistant', 'content': text});
    });
    _scrollToBottom();
  }

  void _addUserMessage(String text) {
    setState(() {
      _messages.add(_NovaMessage(text: text, isUser: true));
      _history.add({'role': 'user', 'content': text});
    });
    _scrollToBottom();
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;
    _addUserMessage(text);
    _textController.clear();
    setState(() => _isThinking = true);

    final user = _userCtrl.user.value!;
    final scenario = AppConstants.novaScenarios
        .firstWhere(
          (s) => s['id'] == _selectedScenario,
      orElse: () => {'title': 'Free Conversation'},
    )['title'] as String;

    try {
      final response = await _gemini.novaChat(
        conversationHistory: List.from(_history),
        userMessage: text,
        nativeLanguage: user.nativeLanguage,
        nativeLangCode: user.nativeLangCode,
        englishLevel: user.englishLevel,
        scenario: scenario,
        occupation: user.occupation,
      );
      _addNovaMessage(response);
      _speech.speak(response);
    } catch (e) {
      _addNovaMessage('Network issue. Please try again! 🔄');
    } finally {
      if (mounted) setState(() => _isThinking = false);
    }
  }

  // FIX 3: startListening takes no callbacks — partial via stream, final via return value
  Future<void> _startVoiceInput() async {
    setState(() => _recognizedText = '');
    final result = await _speech.startListening(localeId: 'en_IN');
    if (result.text.isNotEmpty) _sendMessage(result.text);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            if (_showScenarios)
              Expanded(child: _buildScenarioGrid())
            else ...[
              Expanded(child: _buildChatArea()),
              _buildInputBar(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        children: [
          if (!_showScenarios)
            GestureDetector(
              onTap: () => setState(() => _showScenarios = true),
              child: const Icon(Icons.arrow_back_ios,
                  color: AppTheme.textSecondary, size: 20),
            ),
          if (!_showScenarios) const SizedBox(width: 12),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.purpleGradient,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentPurple.withOpacity(0.4),
                  blurRadius: 12,
                  spreadRadius: 2,
                )
              ],
            ),
            child: const Center(child: Text('🤖', style: TextStyle(fontSize: 22))),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nova AI',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Row(
                children: [
                  CircleAvatar(
                    radius: 4,
                    backgroundColor: AppTheme.accentGreen,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Always active',
                    style: TextStyle(
                      color: AppTheme.accentGreen,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScenarioGrid() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choose a practice scenario',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Nova will guide you through real-world conversations',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemCount: AppConstants.novaScenarios.length,
              itemBuilder: (ctx, i) {
                final scenario = AppConstants.novaScenarios[i];
                return GestureDetector(
                  onTap: () => _selectScenario(
                    scenario['id'] as String,
                    scenario['title'] as String,
                  ),
                  child: Container(
                    decoration: glowDecoration(
                      glowColor: AppTheme.accentPurple,
                      blurRadius: 10,
                      borderRadius: 16,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          scenario['icon'] as String,
                          style: const TextStyle(fontSize: 36),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          scenario['title'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          scenario['desc'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ).animate().fadeIn(delay: Duration(milliseconds: i * 80));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatArea() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length + (_isThinking ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (i == _messages.length) {
          return _buildThinkingBubble();
        }
        final msg = _messages[i];
        return _NovaChatBubble(
          message: msg,
          onPlay: () => _speech.speak(msg.text),
        ).animate().fadeIn(duration: 300.ms);
      },
    );
  }

  Widget _buildThinkingBubble() {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.purpleGradient,
          ),
          child: const Center(child: Text('🤖', style: TextStyle(fontSize: 18))),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              return Container(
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
                  .fadeOut();
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Live partial text preview while user is speaking
          if (_isListening && _recognizedText.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.accentPurple.withOpacity(0.4)),
              ),
              child: Text(
                _recognizedText,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: TextField(
                    controller: _textController,
                    style: const TextStyle(color: AppTheme.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Type in English or Hindi...',
                      hintStyle: TextStyle(color: AppTheme.textMuted),
                      border: InputBorder.none,
                      contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onSubmitted: _sendMessage,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _isListening ? _speech.stopListening : _startVoiceInput,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _isListening
                        ? const LinearGradient(
                        colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                        : AppTheme.purpleGradient,
                    boxShadow: [
                      BoxShadow(
                        color: (_isListening
                            ? AppTheme.errorRed
                            : AppTheme.accentPurple)
                            .withOpacity(0.4),
                        blurRadius: 12,
                      )
                    ],
                  ),
                  child: Icon(
                    _isListening ? Icons.stop : Icons.mic,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _sendMessage(_textController.text),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.accentPurple,
                  ),
                  child: const Icon(Icons.send, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NovaMessage {
  final String text;
  final bool isUser;
  _NovaMessage({required this.text, required this.isUser});
}

class _NovaChatBubble extends StatelessWidget {
  final _NovaMessage message;
  final VoidCallback onPlay;

  const _NovaChatBubble({required this.message, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 50, bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: AppTheme.purpleGradient,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(
            message.text,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.purpleGradient,
          ),
          child: const Center(child: Text('🤖', style: TextStyle(fontSize: 18))),
        ),
        Expanded(
          child: GestureDetector(
            onTap: onPlay,
            child: Container(
              margin: const EdgeInsets.only(right: 50, bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                ),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.volume_up,
                          color: AppTheme.accentCyan.withOpacity(0.7), size: 14),
                      const SizedBox(width: 4),
                      Text(
                        'Tap to hear',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}