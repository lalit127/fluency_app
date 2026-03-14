import 'package:fluency_app/core/theme/app_theme.dart';
import 'package:fluency_app/features/auth/controllers/user_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_animate/flutter_animate.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;

  Future<void> _continueAsGuest() async {
    setState(() => _loading = true);
    try {
      await UserController.to.createUser(name: 'Learner');
      Get.offAllNamed('/onboarding');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Animated background
          _AnimatedBackground(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  // Logo
                  _buildLogo(),
                  const SizedBox(height: 20),
                  // Tagline
                  const Text(
                    'Learn English using\nyour native language',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 18,
                      height: 1.5,
                    ),
                  ).animate().fadeIn(delay: 600.ms),
                  const Spacer(flex: 2),
                  // Auth buttons
                  _buildLoginButtons(),
                  const SizedBox(height: 24),
                  const Text(
                    'By continuing, you agree to our Terms & Privacy Policy',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ).animate().fadeIn(delay: 1000.ms),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
          if (_loading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: AppTheme.accentPurple),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppTheme.primaryGradient,
            boxShadow: [
              BoxShadow(
                color: AppTheme.accentPurple.withOpacity(0.5),
                blurRadius: 30,
                spreadRadius: 8,
              )
            ],
          ),
          child: const Center(
            child: Text('🗣️', style: TextStyle(fontSize: 50)),
          ),
        )
            .animate()
            .scale(duration: 800.ms, curve: Curves.elasticOut)
            .fadeIn(duration: 400.ms),
        const SizedBox(height: 20),
        ShaderMask(
          shaderCallback: (bounds) =>
              AppTheme.primaryGradient.createShader(bounds),
          child: const Text(
            'Fluency',
            style: TextStyle(
              color: Colors.white,
              fontSize: 42,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.3, end: 0),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: AppTheme.accentPurple.withOpacity(0.4)),
          ),
          child: const Text(
            'AI English Coach',
            style: TextStyle(
              color: AppTheme.accentPurple,
              fontSize: 13,
              letterSpacing: 1,
            ),
          ),
        ).animate().fadeIn(delay: 500.ms),
      ],
    );
  }

  Widget _buildLoginButtons() {
    return Column(
      children: [
        _LoginButton(
          icon: '🔍',
          label: 'Continue with Google',
          onTap: _continueAsGuest, // TODO: real Google sign-in
          delay: 700,
        ),
        const SizedBox(height: 12),
        _LoginButton(
          icon: '📱',
          label: 'Continue with Phone',
          onTap: _continueAsGuest,
          delay: 800,
        ),
        const SizedBox(height: 12),
        _LoginButton(
          icon: '✉️',
          label: 'Continue with Email',
          onTap: _continueAsGuest,
          delay: 900,
        ),
      ],
    );
  }
}

class _LoginButton extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;
  final int delay;

  const _LoginButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.delay,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: Duration(milliseconds: delay)).slideY(
          begin: 0.2,
          end: 0,
          delay: Duration(milliseconds: delay),
        );
  }
}

// Animated gradient background
class _AnimatedBackground extends StatefulWidget {
  @override
  State<_AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<_AnimatedBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _animation = Tween(begin: 0.0, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (ctx, _) {
        return Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(_animation.value * 0.4 - 0.2, -0.5),
              radius: 1.2,
              colors: [
                AppTheme.accentPurple.withOpacity(0.15),
                AppTheme.bgDeep,
              ],
            ),
          ),
        );
      },
    );
  }
}
