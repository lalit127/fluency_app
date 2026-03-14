import 'dart:async';
import 'dart:typed_data';
import 'package:fluency_app/core/services/gemini_live_service.dart';
import 'package:fluency_app/core/theme/app_theme.dart';
import 'package:fluency_app/features/auth/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../../core/services/vosk_speech_service.dart';

class NovaLiveCallScreen extends StatefulWidget {
  final String scenario;
  final String scenarioTitle;

  const NovaLiveCallScreen({
    super.key,
    required this.scenario,
    required this.scenarioTitle,
  });

  @override
  State<NovaLiveCallScreen> createState() => _NovaLiveCallScreenState();
}

class _NovaLiveCallScreenState extends State<NovaLiveCallScreen>
    with TickerProviderStateMixin {
  final _liveService = GeminiLiveService.instance;
  final _userCtrl = UserController.to;
  final _speech = SpeechService.instance;
  final _audioPlayer = AudioPlayer();

  bool _isConnecting = true;
  bool _isConnected = false;
  bool _isListening = false;
  bool _novaIsSpeaking = false;
  String _novaTranscript = '';
  String _userTranscript = '';
  final List<String> _conversationLog = [];

  late AnimationController _avatarPulseController;
  late AnimationController _waveController;

  StreamSubscription? _transcriptSub;
  StreamSubscription? _audioSub;
  StreamSubscription? _connectionSub;
  StreamSubscription? _sttListeningSub;
  StreamSubscription? _sttPartialSub;

  @override
  void initState() {
    super.initState();
    _avatarPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    // Listen to speech_to_text state
    _sttListeningSub = _speech.isListeningStream.listen((val) {
      if (mounted) setState(() => _isListening = val);
    });
    _sttPartialSub = _speech.partialText.listen((text) {
      if (mounted) setState(() => _userTranscript = text);
    });

    _connect();
  }

  @override
  void dispose() {
    _avatarPulseController.dispose();
    _waveController.dispose();
    _transcriptSub?.cancel();
    _audioSub?.cancel();
    _connectionSub?.cancel();
    _sttListeningSub?.cancel();
    _sttPartialSub?.cancel();
    _audioPlayer.dispose();
    _liveService.disconnect();
    super.dispose();
  }

  Future<void> _connect() async {
    final user = _userCtrl.user.value!;

    _connectionSub = _liveService.connectionStatus.listen((connected) {
      if (mounted) {
        setState(() {
          _isConnected = connected;
          _isConnecting = !connected;
        });
      }
    });

    _transcriptSub = _liveService.transcripts.listen((text) {
      if (mounted) {
        setState(() {
          _novaTranscript = text;
          _novaIsSpeaking = true;
        });
        if (text.endsWith('.') || text.endsWith('?') || text.endsWith('!')) {
          _conversationLog.add('Nova: $text');
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) setState(() => _novaIsSpeaking = false);
          });
        }
      }
    });

    _audioSub = _liveService.audioOutput.listen((audioData) {
      _playAudioBytes(audioData);
    });

    final connected = await _liveService.connect(
      nativeLanguage: user.nativeLanguage,
      englishLevel: user.englishLevel,
      occupation: user.occupation,
      scenario: widget.scenario,
    );

    if (connected) {
      _liveService.sendTextMessage(
          'Greet the student warmly and introduce the ${widget.scenarioTitle} practice scenario.');
    }
  }

  Future<void> _playAudioBytes(Uint8List pcmData) async {
    setState(() => _novaIsSpeaking = true);
  }

  /// Start recording via speech_to_text instead of record package.
  /// When user stops, final result is sent as text to Gemini Live.
  Future<void> _startRecording() async {
    setState(() => _userTranscript = '');
    final result = await _speech.startListening(localeId: 'en_IN');
    if (result.text.isNotEmpty) {
      _conversationLog.add('You: ${result.text}');
      // Send transcribed text to Gemini Live as a text message
      _liveService.sendTextMessage(result.text);
      setState(() => _userTranscript = result.text);
    }
  }

  Future<void> _stopRecording() async {
    await _speech.stopListening();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.3),
                radius: 1.2,
                colors: [Color(0xFF2D1B69), AppTheme.bgDeep],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(child: _buildCallArea()),
                _buildControlBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Get.back(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.bgCard.withOpacity(0.8),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: AppTheme.textSecondary, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.scenarioTitle,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  _isConnecting
                      ? 'Connecting to Nova...'
                      : _isConnected
                      ? 'Live • Nova AI'
                      : 'Disconnected',
                  style: TextStyle(
                    color: _isConnected
                        ? AppTheme.accentGreen
                        : AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isConnected ? AppTheme.accentGreen : AppTheme.textMuted,
              boxShadow: _isConnected
                  ? [
                BoxShadow(
                  color: AppTheme.accentGreen.withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 2,
                )
              ]
                  : [],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallArea() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _avatarPulseController,
          builder: (ctx, child) {
            final pulse = _novaIsSpeaking
                ? 1.0 + _avatarPulseController.value * 0.08
                : 1.0;
            return Transform.scale(scale: pulse, child: child);
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_novaIsSpeaking) ...[
                AnimatedBuilder(
                  animation: _avatarPulseController,
                  builder: (ctx, _) => Container(
                    width: 180 + _avatarPulseController.value * 30,
                    height: 180 + _avatarPulseController.value * 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.accentPurple
                            .withOpacity(0.3 * (1 - _avatarPulseController.value)),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.purpleGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.accentPurple
                          .withOpacity(_novaIsSpeaking ? 0.6 : 0.3),
                      blurRadius: _novaIsSpeaking ? 30 : 15,
                      spreadRadius: _novaIsSpeaking ? 5 : 2,
                    )
                  ],
                ),
                child: const Center(
                  child: Text('🤖', style: TextStyle(fontSize: 65)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Nova',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isConnecting
              ? 'Setting up your session...'
              : _novaIsSpeaking
              ? 'Speaking...'
              : _isListening
              ? 'Listening to you...'
              : 'Tap mic to speak',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 32),
        if (_novaTranscript.isNotEmpty)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Text(
              _novaTranscript,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ).animate().fadeIn(duration: 300.ms),
        if (_isConnecting)
          const Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(color: AppTheme.accentPurple),
          ),
        const SizedBox(height: 24),
        if (_isListening)
          Container(
            padding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.errorRed.withOpacity(0.15),
              borderRadius: BorderRadius.circular(50),
              border:
              Border.all(color: AppTheme.errorRed.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.errorRed,
                  ),
                )
                    .animate(onPlay: (c) => c.repeat())
                    .fadeOut(duration: 600.ms)
                    .then()
                    .fadeIn(duration: 600.ms),
                const SizedBox(width: 8),
                Text(
                  _userTranscript.isNotEmpty ? _userTranscript : 'Listening...',
                  style:
                  const TextStyle(color: AppTheme.errorRed, fontSize: 13),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildControlBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 40),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          GestureDetector(
            onTap: () {
              _liveService.disconnect();
              Get.back();
            },
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.errorRed,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.errorRed.withOpacity(0.4),
                    blurRadius: 15,
                    spreadRadius: 3,
                  )
                ],
              ),
              child: const Icon(Icons.call_end, color: Colors.white, size: 28),
            ),
          ),
          GestureDetector(
            onTap: _isConnected
                ? (_isListening ? _stopRecording : _startRecording)
                : null,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: _isListening
                    ? const LinearGradient(colors: [
                  Color(0xFFEF4444),
                  Color(0xFFDC2626),
                ])
                    : AppTheme.purpleGradient,
                boxShadow: [
                  BoxShadow(
                    color: (_isListening
                        ? AppTheme.errorRed
                        : AppTheme.accentPurple)
                        .withOpacity(0.5),
                    blurRadius: 20,
                    spreadRadius: 4,
                  )
                ],
              ),
              child: Icon(
                _isListening ? Icons.stop : Icons.mic,
                color: Colors.white,
                size: 36,
              ),
            ),
          )
              .animate(onPlay: (c) => c.repeat())
              .shimmer(duration: 2000.ms, color: Colors.white12),
          GestureDetector(
            onTap: () {},
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.bgCard,
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Icon(
                Icons.volume_up,
                color: AppTheme.textSecondary,
                size: 26,
              ),
            ),
          ),
        ],
      ),
    );
  }
}