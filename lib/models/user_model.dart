class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String nativeLanguage;
  final String nativeLangCode;
  final String occupation;
  final String englishLevel;
  final String userType; // adult / kid
  int streak;
  int totalXp;
  int lessonsCompleted;
  DateTime? lastActiveDate;

  UserModel({
    required this.id,
    required this.name,
    this.email = '',
    this.phone = '',
    required this.nativeLanguage,
    required this.nativeLangCode,
    required this.occupation,
    required this.englishLevel,
    this.userType = 'adult',
    this.streak = 0,
    this.totalXp = 0,
    this.lessonsCompleted = 0,
    this.lastActiveDate,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'native_language': nativeLanguage,
        'native_lang_code': nativeLangCode,
        'occupation': occupation,
        'english_level': englishLevel,
        'user_type': userType,
        'streak': streak,
        'total_xp': totalXp,
        'lessons_completed': lessonsCompleted,
        'last_active_date': lastActiveDate?.toIso8601String(),
      };

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        email: json['email'] ?? '',
        phone: json['phone'] ?? '',
        nativeLanguage: json['native_language'] ?? 'Hindi',
        nativeLangCode: json['native_lang_code'] ?? 'hi',
        occupation: json['occupation'] ?? 'Other',
        englishLevel: json['english_level'] ?? 'A1',
        userType: json['user_type'] ?? 'adult',
        streak: json['streak'] ?? 0,
        totalXp: json['total_xp'] ?? 0,
        lessonsCompleted: json['lessons_completed'] ?? 0,
        lastActiveDate: json['last_active_date'] != null
            ? DateTime.tryParse(json['last_active_date'])
            : null,
      );

  UserModel copyWith({
    String? name,
    String? nativeLanguage,
    String? nativeLangCode,
    String? occupation,
    String? englishLevel,
    String? userType,
    int? streak,
    int? totalXp,
    int? lessonsCompleted,
    DateTime? lastActiveDate,
  }) =>
      UserModel(
        id: id,
        name: name ?? this.name,
        email: email,
        phone: phone,
        nativeLanguage: nativeLanguage ?? this.nativeLanguage,
        nativeLangCode: nativeLangCode ?? this.nativeLangCode,
        occupation: occupation ?? this.occupation,
        englishLevel: englishLevel ?? this.englishLevel,
        userType: userType ?? this.userType,
        streak: streak ?? this.streak,
        totalXp: totalXp ?? this.totalXp,
        lessonsCompleted: lessonsCompleted ?? this.lessonsCompleted,
        lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      );
}
