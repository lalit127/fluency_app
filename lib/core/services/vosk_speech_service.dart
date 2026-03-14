// lib/core/services/vosk_speech_service.dart
// Previously used Vosk — now uses speech_to_text (device ASR).
// All class/method signatures are unchanged — zero breaking changes.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

// ─── WordResult ───────────────────────────────────────────────────────────────

class WordResult {
  final String word;
  final double confidence;
  final double start;
  final double end;

  const WordResult({
    required this.word,
    required this.confidence,
    required this.start,
    required this.end,
  });
}

// ─── VoskResult ───────────────────────────────────────────────────────────────

class VoskResult {
  final String text;
  final List<WordResult> words;
  final double avgConfidence;

  const VoskResult({
    required this.text,
    required this.words,
    required this.avgConfidence,
  });

  bool get isUnclear => avgConfidence < 0.45 || text.trim().isEmpty;

  static VoskResult empty() =>
      const VoskResult(text: '', words: [], avgConfidence: 0.0);

  /// Build from speech_to_text result.
  /// speech_to_text gives one confidence score per utterance — spread across words.
  factory VoskResult.fromSttResult(SpeechRecognitionResult result) {
    final text = result.recognizedWords.trim();
    // If confidence is -1 (unsupported by engine), assume 0.75
    final conf = result.confidence < 0 ? 0.75 : result.confidence;
    final words = text.isEmpty
        ? <WordResult>[]
        : text.split(' ').asMap().entries.map((e) => WordResult(
      word: e.value.toLowerCase(),
      confidence: conf,
      start: e.key.toDouble(),
      end: e.key + 1.0,
    )).toList();
    final avg = words.isEmpty
        ? 0.0
        : words.map((w) => w.confidence).reduce((a, b) => a + b) /
        words.length;
    return VoskResult(text: text, words: words, avgConfidence: avg);
  }
}

// ─── SpeechService ────────────────────────────────────────────────────────────

/// Replaces VoskSpeechService — identical public API.
/// Uses device built-in ASR via speech_to_text package.
class SpeechService {
  static SpeechService? _instance;
  static SpeechService get instance => _instance ??= SpeechService._();

  final _stt = SpeechToText();
  bool _modelReady = false;
  bool _isInitializing = false;
  bool _isListening = false;

  final _tts = FlutterTts();
  bool _ttsReady = false;

  final _listeningStream = StreamController<bool>.broadcast();
  final _partialTextStream = StreamController<String>.broadcast();

  Stream<bool> get isListeningStream => _listeningStream.stream;
  Stream<String> get partialText => _partialTextStream.stream;
  bool get isListening => _isListening;
  bool get modelReady => _modelReady;

  SpeechService._() {
    _initTts();
  }

  // ─── Init ─────────────────────────────────────────────────────────────────

  Future<bool> initModel() async {
    if (_modelReady) return true;
    if (_isInitializing) return false;
    _isInitializing = true;
    try {
      _modelReady = await _stt.initialize(
        onError: (e) => debugPrint('STT error: $e'),
        onStatus: (s) => debugPrint('STT status: $s'),
      );
      debugPrint(_modelReady ? '✅ STT ready' : '❌ STT init failed');
      return _modelReady;
    } catch (e) {
      debugPrint('❌ STT init exception: $e');
      return false;
    } finally {
      _isInitializing = false;
    }
  }

  // ─── Listen ───────────────────────────────────────────────────────────────

  Completer<VoskResult>? _activeCompleter;

  /// Start listening. Returns Future<VoskResult> — same API as before.
  Future<VoskResult> startListening({String localeId = 'en_IN'}) async {
    if (_isListening) await stopListening();
    if (!_modelReady) {
      if (!await initModel()) return VoskResult.empty();
    }

    _activeCompleter = Completer<VoskResult>();
    _isListening = true;
    _listeningStream.add(true);

    try {
      await _stt.listen(
        localeId: localeId,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 5),
        cancelOnError: true,
        partialResults: true,
        onResult: (result) {
          if (!result.finalResult) {
            _partialTextStream.add(result.recognizedWords);
            return;
          }
          if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
            _activeCompleter!.complete(VoskResult.fromSttResult(result));
          }
          _isListening = false;
          _listeningStream.add(false);
        },
      );
    } catch (e) {
      debugPrint('startListening error: $e');
      _isListening = false;
      _listeningStream.add(false);
      return VoskResult.empty();
    }

    return _activeCompleter!.future;
  }

  Future<void> stopListening() async {
    if (!_isListening) return;
    try {
      await _stt.stop();
    } catch (e) {
      debugPrint('stopListening error: $e');
    }
    // Ensure completer resolves even if onResult never fires (silence)
    Future.delayed(const Duration(milliseconds: 500), () {
      if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
        _activeCompleter!.complete(VoskResult.empty());
      }
      _isListening = false;
      _listeningStream.add(false);
    });
  }

  Future<void> cancelListening() async {
    try {
      await _stt.cancel();
    } catch (_) {}
    _activeCompleter?.complete(VoskResult.empty());
    _activeCompleter = null;
    _isListening = false;
    _listeningStream.add(false);
  }

  // ─── TTS ──────────────────────────────────────────────────────────────────

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-IN');
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      _ttsReady = true;
    } catch (e) {
      debugPrint('TTS init error: $e');
    }
  }

  Future<void> speak(String text, {bool isHindi = false}) async {
    if (!_ttsReady) await _initTts();
    try {
      await _tts.stop();
      await _tts.setLanguage(isHindi ? 'hi-IN' : 'en-IN');
      // Slightly slower for Hindi (easier to follow), normal for English
      await _tts.setSpeechRate(isHindi ? 0.42 : 0.48);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak error: $e');
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  void onTtsDone(VoidCallback cb) => _tts.setCompletionHandler(cb);

  void dispose() {
    _listeningStream.close();
    _partialTextStream.close();
  }
}