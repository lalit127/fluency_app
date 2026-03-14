enum LessonState { locked, unlocked, completed }

class LessonModel {
  final String id;
  final String title;
  final String type;
  final String section;
  final int week;
  final int xp;
  final String level;
  LessonState state;
  int score;
  int xpEarned;

  LessonModel({
    required this.id,
    required this.title,
    required this.type,
    required this.section,
    required this.week,
    required this.xp,
    required this.level,
    this.state = LessonState.locked,
    this.score = 0,
    this.xpEarned = 0,
  });

  String get typeIcon {
    switch (type) {
      case 'translate':
        return '🔤';
      case 'learn':
        return '📖';
      case 'fluency':
        return '🚀';
      case 'conversation':
        return '💬';
      case 'interview':
        return '💼';
      case 'office':
        return '🏢';
      case 'speaking':
        return '🎤';
      default:
        return '📝';
    }
  }

  String get difficultyLabel {
    switch (level) {
      case 'A1':
        return 'Beginner';
      case 'A2':
        return 'Elementary';
      case 'B1':
        return 'Intermediate';
      case 'B2':
        return 'Upper Intermediate';
      case 'C1':
        return 'Advanced';
      default:
        return 'Beginner';
    }
  }

  int get estimatedMinutes {
    switch (type) {
      case 'learn':
        return 5;
      case 'translate':
        return 8;
      case 'fluency':
        return 10;
      case 'conversation':
        return 15;
      case 'interview':
        return 20;
      default:
        return 10;
    }
  }

  factory LessonModel.fromMap(Map<String, dynamic> map) => LessonModel(
        id: map['id'],
        title: map['title'],
        type: map['type'],
        section: map['section'],
        week: map['week'],
        xp: map['xp'],
        level: map['level'],
      );
}

class LessonQuestion {
  final int id;
  final String sourceText;
  final String correctAnswer;
  final List<String> alternativeAnswers;
  final String grammarTip;
  final int xp;

  LessonQuestion({
    required this.id,
    required this.sourceText,
    required this.correctAnswer,
    required this.alternativeAnswers,
    required this.grammarTip,
    required this.xp,
  });

  factory LessonQuestion.fromJson(Map<String, dynamic> json) => LessonQuestion(
        id: json['id'] ?? 0,
        sourceText: json['source_text'] ?? '',
        correctAnswer: json['correct_answer'] ?? '',
        alternativeAnswers: List<String>.from(json['alternative_answers'] ?? []),
        grammarTip: json['grammar_tip'] ?? '',
        xp: json['xp'] ?? 10,
      );
}
