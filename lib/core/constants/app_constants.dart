class AppConstants {
  // Gemini API
  static const String geminiApiKey = '';
  static const String geminiModel = 'gemini-2.5-flash-lite';
  static const String geminiLiveModel = 'gemini-2.5-flash-live-001';

  // DB
  static const String dbName = 'fluency.db';
  static const int dbVersion = 1;

  // Tables
  static const String tableUsers = 'users';
  static const String tableLessons = 'lessons';
  static const String tableProgress = 'progress';
  static const String tableCachedContent = 'cached_content';
  static const String tableConversations = 'conversations';

  // Storage Keys
  static const String keyUserId = 'user_id';
  static const String keyUserName = 'user_name';
  static const String keyNativeLanguage = 'native_language';
  static const String keyOccupation = 'occupation';
  static const String keyEnglishLevel = 'english_level';
  static const String keyUserType = 'user_type';
  static const String keyOnboardingDone = 'onboarding_done';
  static const String keyStreak = 'streak';
  static const String keyTotalXp = 'total_xp';
  static const String keyLastActiveDate = 'last_active_date';

  // Native Languages
  static const List<Map<String, String>> nativeLanguages = [
    {'code': 'hi', 'name': 'हिन्दी', 'english': 'Hindi'},
    {'code': 'ta', 'name': 'தமிழ்', 'english': 'Tamil'},
    {'code': 'te', 'name': 'తెలుగు', 'english': 'Telugu'},
    {'code': 'ml', 'name': 'മലയാളം', 'english': 'Malayalam'},
    {'code': 'kn', 'name': 'ಕನ್ನಡ', 'english': 'Kannada'},
    {'code': 'mr', 'name': 'मराठी', 'english': 'Marathi'},
    {'code': 'bn', 'name': 'বাংলা', 'english': 'Bengali'},
    {'code': 'gu', 'name': 'ગુજરાતી', 'english': 'Gujarati'},
  ];

  // English Levels
  static const List<Map<String, dynamic>> englishLevels = [
    {
      'level': 'A1',
      'emoji': '🌱',
      'desc_hi': 'Ek time par sirf ek word bol sakta hoon',
      'desc_en': 'I can only speak individual words',
    },
    {
      'level': 'A2',
      'emoji': '🌿',
      'desc_hi': 'Toote sentences bol sakta hoon, lekin full sentences nahi',
      'desc_en': 'I can speak broken sentences but not full ones',
    },
    {
      'level': 'B1',
      'emoji': '🌳',
      'desc_hi': 'Poore sentences bol sakta hoon lekin grammar mistakes hote hain',
      'desc_en': 'I can speak full sentences but with grammar mistakes',
    },
    {
      'level': 'B2',
      'emoji': '🚀',
      'desc_hi': 'Fluently bol sakta hoon lekin accent/fluency improve karna hai',
      'desc_en': 'Conversational but not fluent',
    },
    {
      'level': 'C1',
      'emoji': '⭐',
      'desc_hi': 'Advanced fluency chahiye',
      'desc_en': 'I want advanced fluency',
    },
  ];

  // Occupations
  static const List<String> occupations = [
    'College',
    'Work',
    'Home Maker',
    'Teacher',
    'Job Seeker',
    'Other',
  ];

  // Lesson Curriculum
  static const List<Map<String, dynamic>> lessonCurriculum = [
    // Week 1
    {'id': 'w1_l1', 'week': 1, 'section': 'SECTION 1', 'title': 'Translate: Prepositions of Time', 'type': 'translate', 'xp': 20, 'level': 'A1'},
    {'id': 'w1_l2', 'week': 1, 'section': 'SECTION 1', 'title': 'Time prepositions: Learn', 'type': 'learn', 'xp': 30, 'level': 'A1'},
    {'id': 'w1_l3', 'week': 1, 'section': 'SECTION 1', 'title': 'Translate: Simple Past Tense – Review', 'type': 'translate', 'xp': 25, 'level': 'A1'},
    {'id': 'w1_l4', 'week': 1, 'section': 'SECTION 1', 'title': 'Simple past: Learn', 'type': 'learn', 'xp': 30, 'level': 'A1'},
    {'id': 'w1_l5', 'week': 1, 'section': 'SECTION 1', 'title': 'Time prepositions: Fluency Booster', 'type': 'fluency', 'xp': 40, 'level': 'A1'},
    // Week 2
    {'id': 'w2_l1', 'week': 2, 'section': 'SECTION 2', 'title': 'Simple future: Fluency Booster', 'type': 'fluency', 'xp': 40, 'level': 'A2'},
    {'id': 'w2_l2', 'week': 2, 'section': 'SECTION 2', 'title': 'Translate: Present Continuous – Review', 'type': 'translate', 'xp': 25, 'level': 'A2'},
    {'id': 'w2_l3', 'week': 2, 'section': 'SECTION 2', 'title': 'Present continuous: Learn', 'type': 'learn', 'xp': 30, 'level': 'A2'},
    {'id': 'w2_l4', 'week': 2, 'section': 'SECTION 2', 'title': 'Place prepositions: Fluency Booster', 'type': 'fluency', 'xp': 40, 'level': 'A2'},
    {'id': 'w2_l5', 'week': 2, 'section': 'SECTION 2', 'title': 'Present continuous: Fluency Booster', 'type': 'fluency', 'xp': 40, 'level': 'A2'},
    // Week 3
    {'id': 'w3_l1', 'week': 3, 'section': 'SECTION 3', 'title': 'Daily Conversations', 'type': 'conversation', 'xp': 50, 'level': 'B1'},
    {'id': 'w3_l2', 'week': 3, 'section': 'SECTION 3', 'title': 'Job Interview Practice', 'type': 'interview', 'xp': 60, 'level': 'B1'},
    {'id': 'w3_l3', 'week': 3, 'section': 'SECTION 3', 'title': 'Office Communication', 'type': 'office', 'xp': 50, 'level': 'B1'},
    {'id': 'w3_l4', 'week': 3, 'section': 'SECTION 3', 'title': 'Public Speaking Basics', 'type': 'speaking', 'xp': 70, 'level': 'B2'},
  ];

  // Nova AI Scenarios
  static const List<Map<String, dynamic>> novaScenarios = [
    {'id': 'daily', 'title': 'Daily Conversation', 'icon': '💬', 'desc': 'Practice everyday English'},
    {'id': 'interview', 'title': 'Job Interview', 'icon': '💼', 'desc': 'Nail your next interview'},
    {'id': 'travel', 'title': 'Travel English', 'icon': '✈️', 'desc': 'Navigate abroad with ease'},
    {'id': 'office', 'title': 'Office Communication', 'icon': '🏢', 'desc': 'Professional workplace English'},
    {'id': 'shopping', 'title': 'Shopping & Services', 'icon': '🛒', 'desc': 'Buy things and seek help'},
    {'id': 'phone', 'title': 'Phone Calls', 'icon': '📞', 'desc': 'Talk on the phone confidently'},
  ];
}
