import 'package:fluency_app/core/constants/app_constants.dart';
import 'package:fluency_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/services/gemini_service.dart';
import '../../../core/services/speech_service.dart';
import '../../auth/controllers/user_controller.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  String? selectedLanguage;
  String? selectedLangCode;
  String selectedUserType = 'adult';
  String? selectedOccupation;
  String? selectedLevel;
  bool _loadingGreeting = false;
  String _greetingText = '';

  final _speech = SpeechService.instance;
  final _gemini = GeminiService.instance;
  final _userCtrl = UserController.to;

  void _nextPage() {
    if (_currentPage == 4) {
      _finishOnboarding();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
    setState(() => _currentPage++);
  }

  Future<void> _finishOnboarding() async {
    await _userCtrl.completeOnboarding(
      nativeLanguage: selectedLanguage!,
      nativeLangCode: selectedLangCode!,
      userType: selectedUserType,
      occupation: selectedOccupation!,
      englishLevel: selectedLevel!,
    );
    await _userCtrl.updateStreak();
    Get.offAllNamed('/home');
  }

  Future<void> _loadGreeting() async {
    setState(() => _loadingGreeting = true);
    try {
      final greeting = await _gemini.getOnboardingGreeting(
        nativeLanguage: selectedLanguage!,
        nativeLangCode: selectedLangCode!,
        englishLevel: selectedLevel!,
        occupation: selectedOccupation!,
        userName: _userCtrl.displayName,
      );
      setState(() {
        _greetingText = greeting;
        _loadingGreeting = false;
      });
      _speech.speak(_greetingText);
    } catch (e) {
      setState(() {
        _greetingText = 'Namaste! Main Nova hoon. Aapki English journey abhi shuru hoti hai! 🌟';
        _loadingGreeting = false;
      });
    }
  }

  bool get _canProceed {
    switch (_currentPage) {
      case 0: return selectedLanguage != null;
      case 1: return true;
      case 2: return selectedOccupation != null;
      case 3: return selectedLevel != null;
      case 4: return true;
      default: return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        children: [
          Container(decoration: const BoxDecoration(gradient: AppTheme.bgGradient)),
          ..._buildStars(),
          SafeArea(
            child: Column(
              children: [
                _buildProgressBar(),
                // FIX: Expanded gives PageView bounded height inside Column
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _LanguageSelectionPage(
                        selected: selectedLanguage,
                        onSelect: (name, code) => setState(() {
                          selectedLanguage = name;
                          selectedLangCode = code;
                        }),
                      ),
                      _UserTypePage(
                        selected: selectedUserType,
                        selectedOccupation: selectedOccupation,
                        onTypeSelect: (t) => setState(() => selectedUserType = t),
                        onOccupationSelect: (o) => setState(() => selectedOccupation = o),
                      ),
                      _OccupationPageFallback(
                        selected: selectedOccupation,
                        onSelect: (o) => setState(() => selectedOccupation = o),
                      ),
                      _LevelSelectionPage(
                        selected: selectedLevel,
                        nativeLanguage: selectedLanguage ?? 'Hindi',
                        onSelect: (l) => setState(() => selectedLevel = l),
                      ),
                      _AvatarGreetingPage(
                        greeting: _greetingText,
                        isLoading: _loadingGreeting,
                        onPlay: () => _speech.speak(_greetingText),
                      ),
                    ],
                  ),
                ),
                _buildNextButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStars() {
    return [
      Positioned(top: 100, right: 30, child: _Star(size: 8, opacity: 0.4)),
      Positioned(top: 200, left: 20, child: _Star(size: 6, opacity: 0.3)),
      Positioned(bottom: 300, right: 60, child: _Star(size: 10, opacity: 0.2)),
    ];
  }

  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: List.generate(5, (i) {
          return Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: i <= _currentPage ? AppTheme.accentPurple : AppTheme.borderColor,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNextButton() {
    final labels = [
      'Select Language', 'Continue', 'Continue', 'Continue', "Let's Begin! 🚀",
    ];

    void handleNext() {
      if (_currentPage == 3 && selectedLevel != null) {
        _nextPage();
        _loadGreeting();
      } else {
        _nextPage();
      }
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _canProceed ? handleNext : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _canProceed ? AppTheme.accentPurple : AppTheme.borderColor,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
          ),
          child: Text(
            labels[_currentPage],
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

// ─── Page 1: Language Selection ───────────────────────────────────────────────

class _LanguageSelectionPage extends StatelessWidget {
  final String? selected;
  final Function(String, String) onSelect;
  const _LanguageSelectionPage({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    // FIX: Use Column with Expanded->ListView so height is bounded by PageView
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AvatarHeader(tagline: 'Learn English using\nyour native language'),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'What is your native language?',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: AppConstants.nativeLanguages.length,
            itemBuilder: (ctx, i) {
              final lang = AppConstants.nativeLanguages[i];
              final isSelected = selected == lang['english'];
              return _OptionTile(
                label: lang['name']!,
                isSelected: isSelected,
                onTap: () => onSelect(lang['english']!, lang['code']!),
              ).animate().fadeIn(delay: Duration(milliseconds: i * 60));
            },
          ),
        ),
      ],
    );
  }
}

// ─── Page 2: User Type + Occupation ──────────────────────────────────────────

class _UserTypePage extends StatelessWidget {
  final String selected;
  final String? selectedOccupation;
  final Function(String) onTypeSelect;
  final Function(String) onOccupationSelect;

  const _UserTypePage({
    required this.selected,
    required this.selectedOccupation,
    required this.onTypeSelect,
    required this.onOccupationSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AvatarHeader(tagline: 'Customise learning\nbased on your needs!'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fill the student\'s details',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Row(
                    children: ['adult', 'kid'].map((type) {
                      final isSelected = selected == type;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => onTypeSelect(type),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              gradient: isSelected ? AppTheme.purpleGradient : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              type == 'adult' ? 'Adult' : 'Kid',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isSelected ? Colors.white : AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'What is your occupation?',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppConstants.occupations.map((occ) {
                    final isSelected = selectedOccupation == occ;
                    return GestureDetector(
                      onTap: () => onOccupationSelect(occ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: isSelected ? AppTheme.purpleGradient : null,
                          color: isSelected ? null : AppTheme.bgCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? AppTheme.accentPurple : AppTheme.borderColor,
                          ),
                        ),
                        child: Text(
                          occ,
                          style: TextStyle(
                            color: isSelected ? Colors.white : AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OccupationPageFallback extends StatelessWidget {
  final String? selected;
  final Function(String) onSelect;
  const _OccupationPageFallback({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

// ─── Page 4: Level Selection ──────────────────────────────────────────────────

class _LevelSelectionPage extends StatelessWidget {
  final String? selected;
  final String nativeLanguage;
  final Function(String) onSelect;

  const _LevelSelectionPage({
    required this.selected,
    required this.nativeLanguage,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AvatarHeader(tagline: 'आपकी English level क्या है?', useLarge: true),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            itemCount: AppConstants.englishLevels.length,
            itemBuilder: (ctx, i) {
              final lvl = AppConstants.englishLevels[i];
              final isSelected = selected == lvl['level'];
              return GestureDetector(
                onTap: () => onSelect(lvl['level'] as String),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.accentPurple.withOpacity(0.15)
                        : AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? AppTheme.accentPurple : AppTheme.borderColor,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(lvl['emoji'] as String, style: const TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          lvl['desc_hi'] as String,
                          style: TextStyle(
                            color: isSelected ? AppTheme.textPrimary : AppTheme.textSecondary,
                            fontSize: 15,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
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
    );
  }
}

// ─── Page 5: Avatar Greeting ──────────────────────────────────────────────────

class _AvatarGreetingPage extends StatelessWidget {
  final String greeting;
  final bool isLoading;
  final VoidCallback onPlay;

  const _AvatarGreetingPage({
    required this.greeting,
    required this.isLoading,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.purpleGradient,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentPurple.withOpacity(0.4),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: const Center(child: Text('🤖', style: TextStyle(fontSize: 80))),
          ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
          const SizedBox(height: 32),
          const Text(
            'Meet Nova!',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 28, fontWeight: FontWeight.bold),
          ).animate().fadeIn(delay: 400.ms),
          const SizedBox(height: 8),
          const Text(
            'Your personal AI English coach',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
          ).animate().fadeIn(delay: 500.ms),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: glowDecoration(borderRadius: 20),
            child: isLoading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.accentPurple))
                : Column(
              children: [
                Text(
                  greeting,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppTheme.textPrimary, fontSize: 16, height: 1.6),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: onPlay,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentPurple.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: AppTheme.accentPurple.withOpacity(0.5)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up, color: AppTheme.accentPurple, size: 18),
                        SizedBox(width: 8),
                        Text('Play', style: TextStyle(color: AppTheme.accentPurple)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 600.ms),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────

class _AvatarHeader extends StatelessWidget {
  final String tagline;
  final bool useLarge;
  const _AvatarHeader({required this.tagline, this.useLarge = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: useLarge ? 200 : 180,
      width: double.infinity,
      child: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1B1D3E), Color(0xFF0E0F1A)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 0,
            child: SizedBox(
              width: useLarge ? 130 : 110,
              height: useLarge ? 160 : 140,
              child: const Center(child: Text('🤖', style: TextStyle(fontSize: 72))),
            ),
          ),
          Positioned(
            right: 20,
            top: 40,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                tagline,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: AppTheme.accentPurpleLight,
                  fontSize: useLarge ? 20 : 17,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                ),
              ),
            ),
          ),
          const Positioned(
            right: 40, top: 20,
            child: Text('✦', style: TextStyle(color: Colors.white38, fontSize: 14)),
          ),
          const Positioned(
            right: 160, top: 60,
            child: Text('✦', style: TextStyle(color: Colors.white24, fontSize: 10)),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _OptionTile({required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentPurple.withOpacity(0.15) : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppTheme.accentPurple : AppTheme.borderColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppTheme.textPrimary : AppTheme.textSecondary,
            fontSize: 18,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _Star extends StatelessWidget {
  final double size;
  final double opacity;
  const _Star({required this.size, required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Icon(Icons.star, color: Colors.white, size: size),
    );
  }
}