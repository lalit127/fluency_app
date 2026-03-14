# 🗣️ Fluency — AI English Coach for India

A production-grade Flutter app that helps Indian learners become fluent in English through AI-powered speaking practice, powered by **Gemini API (Flash + Live)**.

---

## 📱 Screenshots Overview

| Login | Onboarding | Skill Tree | Speaking Practice | Nova AI |
|-------|-----------|------------|------------------|---------|
| Dark minimal | 5-step flow | Duolingo-style | Chat + voice | Live call + text |

---

## 🏗️ Architecture

```
lib/
├── core/
│   ├── constants/      → AppConstants (languages, levels, curriculum)
│   ├── services/
│   │   ├── gemini_service.dart       → Text AI (with caching)
│   │   ├── gemini_live_service.dart  → WebSocket real-time voice
│   │   ├── speech_service.dart       → STT + TTS (on-device)
│   │   └── cache_service.dart        → SQLite cache (cost saving)
│   └── theme/          → Dark gamified theme
├── models/             → UserModel, LessonModel
└── features/
    ├── auth/           → Login, Profile, UserController
    ├── onboarding/     → 5-step onboarding flow
    ├── home/           → Skill tree, Main scaffold
    ├── speaking/       → Lesson card, Speaking practice
    ├── nova_ai/        → Nova chat, Nova live call
    └── premium/        → Premium features + pricing
```

---

## 💰 Cost-Effective Design (KEY FEATURE)

The app uses a **deterministic caching strategy** to avoid redundant API calls:

```
Cache Key = lessonId + nativeLangCode + englishLevel + occupation + userType
```

### How it works:

1. **First user** with Hindi + A1 + JobSeeker → API called once → cached in SQLite
2. **Same user** returns → cache hit → 0 API calls
3. **Different user** with same profile → cache hit → 0 API calls
4. **Different profile** → API called once → cached separately

### What's cached:
- ✅ Lesson questions (10 per lesson) — **never regenerated for same profile**
- ✅ Onboarding greetings — per language+level+occupation combo
- ❌ Answer evaluations — must be fresh (depends on user input)
- ❌ Nova AI conversations — real-time, stateful

### Estimated API savings: **70-90%** after initial population

---

## 🚀 Quick Start

### 1. Prerequisites

```bash
flutter --version  # needs Flutter 3.19+
dart --version     # needs Dart 3.2+
```

### 2. Get your Gemini API Key

1. Go to [Google AI Studio](https://aistudio.google.com)
2. Click "Get API Key"
3. Enable **Gemini 2.0 Flash** and **Gemini Live API**

### 3. Configure the API key

Open `lib/core/constants/app_constants.dart`:

```dart
static const String geminiApiKey = 'YOUR_GEMINI_API_KEY_HERE';
```

⚠️ **Production tip**: Use environment variables or Firebase Remote Config instead.

### 4. Install dependencies

```bash
cd fluency_app
flutter pub get
```

### 5. Android setup

In `android/app/build.gradle`, ensure:
```gradle
android {
    compileSdkVersion 34
    defaultConfig {
        minSdkVersion 21
        targetSdkVersion 34
    }
}
```

### 6. iOS setup (if needed)

The `ios/Runner/Info.plist` already has microphone permissions set.

### 7. Run

```bash
flutter run
```

---

## 🧠 AI Features

### Gemini Flash (Text AI)
- Used for: Lesson generation, answer evaluation, Nova text chat
- Model: `gemini-2.0-flash`
- Caching: SQLite-based deterministic caching

### Gemini Live (Voice AI)
- Used for: Nova live voice call sessions
- Model: `gemini-2.0-flash-live-001`
- Protocol: WebSocket (bidirectional audio + text)
- Audio format: PCM16 @ 16kHz

### On-Device (Free)
- Speech-to-Text: `speech_to_text` (uses device STT)
- Text-to-Speech: `flutter_tts` (uses device TTS)
- No API cost for STT/TTS during regular practice

---

## 📊 Database Schema

```sql
-- Cached lesson content (main cost-saving table)
cached_content (
  cache_key TEXT UNIQUE,  -- deterministic key
  content TEXT,           -- JSON lesson data
  created_at INTEGER,
  hit_count INTEGER       -- tracks savings
)

-- User progress
progress (
  lesson_id TEXT,
  user_id TEXT,
  completed INTEGER,
  score INTEGER,
  xp_earned INTEGER,
  attempts INTEGER
)

-- Conversation history
conversations (
  session_id TEXT,
  user_id TEXT,
  role TEXT,
  message TEXT,
  timestamp INTEGER
)
```

---

## 📱 App Flow

```
Splash → Login → Onboarding (5 steps) → Home (Skill Tree)
                                              ↓
                                    Tap lesson node
                                              ↓
                                    Lesson Card (details)
                                              ↓
                                    Speaking Practice
                                    (AI questions + mic)
                                              ↓
                                    Nova AI Tab
                                    ├── Text Chat
                                    └── Live Voice Call (Gemini Live)
```

---

## 🎮 Gamification

| Feature | Details |
|---------|---------|
| XP System | Each lesson gives 20-70 XP |
| Daily Streak | 🔥 Tracked with SharedPreferences |
| Level Badges | 🌱 Beginner → ⭐ Expert |
| Lesson States | Locked → Unlocked → Completed |

---

## 🌐 Supported Languages

Hindi, Tamil, Telugu, Malayalam, Kannada, Marathi, Bengali, Gujarati

---

## 📦 Key Dependencies

| Package | Purpose |
|---------|---------|
| `google_generative_ai` | Gemini text API |
| `web_socket_channel` | Gemini Live WebSocket |
| `speech_to_text` | On-device STT |
| `flutter_tts` | On-device TTS |
| `sqflite` | Local SQLite caching |
| `get` | State management + routing |
| `flutter_animate` | Smooth animations |
| `record` | Audio recording (Live API) |

---

## 🔧 Configuration Reference

```dart
// app_constants.dart
geminiApiKey      → Your API key
geminiModel       → 'gemini-2.0-flash'
geminiLiveModel   → 'gemini-2.0-flash-live-001'

// To add more languages:
nativeLanguages   → Add {code, name, english} map

// To add more lessons:
lessonCurriculum  → Add lesson maps

// To add Nova scenarios:
novaScenarios     → Add {id, title, icon, desc} maps
```

---

## 🛣️ Roadmap (Phase 2+)

- [ ] Firebase Auth (Google Sign-In)
- [ ] Firebase Firestore (cloud sync)
- [ ] Pronunciation scoring with Gemini
- [ ] Leaderboard
- [ ] Push notifications (streak reminders)
- [ ] Payment integration (Razorpay)
- [ ] Avatar animation (Rive)
- [ ] Offline mode improvements
