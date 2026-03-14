import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../constants/app_constants.dart';

/// Gemini Live API — bidirectional streaming for real-time conversation.
/// Uses gemini-2.0-flash-live-001 model via WebSocket.
class GeminiLiveService {
  static GeminiLiveService? _instance;
  static GeminiLiveService get instance =>
      _instance ??= GeminiLiveService._();

  WebSocketChannel? _channel;
  bool _isConnected   = false;
  bool _isSessionActive = false;

  // Use broadcast controllers that stay alive across reconnects
  final _transcriptController  = StreamController<String>.broadcast();
  final _audioOutputController = StreamController<Uint8List>.broadcast();
  final _connectionController  = StreamController<bool>.broadcast();
  // Internal completer for setup handshake
  Completer<bool>? _setupCompleter;

  Stream<String>   get transcripts      => _transcriptController.stream;
  Stream<Uint8List> get audioOutput     => _audioOutputController.stream;
  Stream<bool>     get connectionStatus => _connectionController.stream;
  bool get isConnected    => _isConnected;
  bool get isSessionActive => _isSessionActive;

  GeminiLiveService._();

  // ─── Connect ──────────────────────────────────────────────────────────────

  Future<bool> connect({
    required String nativeLanguage,
    required String englishLevel,
    required String occupation,
    required String scenario,
  }) async {
    // Disconnect cleanly if already running
    if (_isConnected) await disconnect();

    _setupCompleter = Completer<bool>();

    final apiKey = AppConstants.geminiApiKey;
    final model  = AppConstants.geminiLiveModel;
    final wsUrl  =
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage'
        '.v1beta.GenerativeService.BidiGenerateContent?key=$apiKey';

    try {
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

      // Start listening BEFORE sending setup so we don't miss setupComplete
      _channel!.stream.listen(
        _handleMessage,
        onError: (error) {
          debugPrint('[GeminiLive] WebSocket error: $error');
          _isConnected = false;
          _connectionController.add(false);
          if (_setupCompleter != null && !_setupCompleter!.isCompleted) {
            _setupCompleter!.complete(false);
          }
        },
        onDone: () {
          debugPrint('[GeminiLive] WebSocket closed');
          _isConnected = false;
          _isSessionActive = false;
          _connectionController.add(false);
        },
      );

      // Send setup message
      _channel!.sink.add(json.encode(_buildSetupMessage(
        model:          model,
        nativeLanguage: nativeLanguage,
        englishLevel:   englishLevel,
        occupation:     occupation,
        scenario:       scenario,
      )));

      debugPrint('[GeminiLive] Setup sent — waiting for setupComplete...');

      // Wait up to 10 seconds for setupComplete acknowledgement
      final connected = await _setupCompleter!.future
          .timeout(const Duration(seconds: 10), onTimeout: () {
        debugPrint('[GeminiLive] Setup timeout — assuming connected');
        // Some API versions don't send setupComplete — assume ok
        return true;
      });

      if (connected) {
        _isConnected    = true;
        _isSessionActive = true;
        _connectionController.add(true);
        debugPrint('[GeminiLive] Connected ✅');
      }
      return connected;
    } catch (e) {
      debugPrint('[GeminiLive] Connect error: $e');
      _connectionController.add(false);
      return false;
    }
  }

  // ─── Send audio (PCM16 @ 16kHz) ──────────────────────────────────────────

  void sendAudioChunk(Uint8List pcm16Data) {
    if (!_isConnected || _channel == null) return;
    _channel!.sink.add(json.encode({
      'realtime_input': {
        'media_chunks': [
          {
            'data': base64Encode(pcm16Data),
            'mime_type': 'audio/pcm;rate=16000',
          }
        ]
      }
    }));
  }

  // ─── Send text ────────────────────────────────────────────────────────────

  void sendTextMessage(String text) {
    if (!_isConnected || _channel == null) return;
    debugPrint('[GeminiLive] Sending text: $text');
    _channel!.sink.add(json.encode({
      'client_content': {
        'turns': [
          {
            'role': 'user',
            'parts': [
              {'text': text}
            ]
          }
        ],
        'turn_complete': true,
      }
    }));
  }

  // ─── Handle incoming messages ─────────────────────────────────────────────

  void _handleMessage(dynamic data) {
    try {
      final msg = json.decode(
        data is String ? data : utf8.decode(data as List<int>),
      ) as Map<String, dynamic>;

      // ── setupComplete — server is ready ───────────────────────────────────
      if (msg.containsKey('setupComplete')) {
        debugPrint('[GeminiLive] setupComplete received');
        if (_setupCompleter != null && !_setupCompleter!.isCompleted) {
          _setupCompleter!.complete(true);
        }
        return;
      }

      // ── serverContent — AI response ───────────────────────────────────────
      if (msg.containsKey('serverContent')) {
        final sc = msg['serverContent'] as Map<String, dynamic>;
        final modelTurn = sc['modelTurn'] as Map<String, dynamic>?;

        if (modelTurn != null) {
          final parts = modelTurn['parts'] as List? ?? [];
          for (final part in parts) {
            final p = part as Map<String, dynamic>;

            // Text transcript
            if (p.containsKey('text')) {
              final text = p['text'] as String;
              if (text.trim().isNotEmpty) {
                debugPrint('[GeminiLive] Transcript: $text');
                _transcriptController.add(text);
              }
            }

            // Audio bytes
            if (p.containsKey('inlineData')) {
              final inlineData = p['inlineData'] as Map<String, dynamic>;
              if ((inlineData['mimeType'] as String? ?? '')
                  .startsWith('audio/pcm')) {
                final audioBytes = base64Decode(inlineData['data'] as String);
                _audioOutputController.add(audioBytes);
              }
            }
          }
        }

        final turnComplete = sc['turnComplete'] as bool? ?? false;
        if (turnComplete) debugPrint('[GeminiLive] Turn complete');
      }
    } catch (e) {
      debugPrint('[GeminiLive] Message parse error: $e');
    }
  }

  // ─── Disconnect ───────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    _isConnected     = false;
    _isSessionActive = false;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _setupCompleter = null;
    debugPrint('[GeminiLive] Disconnected');
  }

  // ─── Builders ─────────────────────────────────────────────────────────────

  Map<String, dynamic> _buildSetupMessage({
    required String model,
    required String nativeLanguage,
    required String englishLevel,
    required String occupation,
    required String scenario,
  }) {
    return {
      'setup': {
        'model': 'models/$model',
        'generation_config': {
          'response_modalities': ['AUDIO', 'TEXT'],
          'speech_config': {
            'voice_config': {
              'prebuilt_voice_config': {'voice_name': 'Aoede'}
            }
          }
        },
        'system_instruction': {
          'parts': [
            {'text': _buildSystemPrompt(
              nativeLanguage: nativeLanguage,
              englishLevel:   englishLevel,
              occupation:     occupation,
              scenario:       scenario,
            )}
          ]
        }
      }
    };
  }

  String _buildSystemPrompt({
    required String nativeLanguage,
    required String englishLevel,
    required String occupation,
    required String scenario,
  }) {
    return '''
You are Nova, a warm and encouraging AI English tutor for Indian learners.

Student Profile:
- Native language: $nativeLanguage
- English level: $englishLevel
- Occupation: $occupation
- Practice scenario: $scenario

Your speaking style:
- Speak clearly at a moderate, slow pace — suitable for $englishLevel level learners
- Use simple vocabulary appropriate to their level
- Mix occasional $nativeLanguage words for warmth (like "Bilkul!" or "Bahut acha!")
- Be encouraging, never harsh
- Correct mistakes gently: acknowledge what they said, then model the correct form
- Keep responses short — 2-3 sentences max
- Ask a follow-up question to keep conversation going

Current scenario: $scenario. Guide the student through realistic practice for this scenario.
''';
  }
}