// lib/core/services/speech_service.dart
// Re-exports SpeechService (backed by speech_to_text).
// Kept for backward compatibility with onboarding_screen.dart imports.
export 'vosk_speech_service.dart' show SpeechService, VoskResult, WordResult;
