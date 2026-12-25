import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_text_field.dart';
import 'auth_gate.dart';

class _Img {
  static const logo = 'assets/images/SecureU_logo.png';
  static const emergency = 'assets/images/emergency.png';
  static const phone = 'assets/images/phone.png';
  static const header = 'assets/images/header.png';
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _controller = PageController();
  Timer? _timer;
  bool _showSplash = true;
  int _index = 0;

  static const int _pageCount = 3;

  @override
  void initState() {
    super.initState();
    // Landing Page 1 shows for 2.5 seconds.
    _timer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      if (AuthService.instance.currentSession != null) {
        // Already logged in: skip onboarding and go straight in.
        _goToAuth();
      } else {
        setState(() => _showSplash = false);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _goToAuth() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  }

  void _next() {
    if (_index == _pageCount - 1) {
      _goToAuth(); // "Get Started"
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _showSplash
            ? const _SplashPage(key: ValueKey('splash'))
            : _buildOnboarding(),
      ),
    );
  }

  Widget _buildOnboarding() {
    final isLast = _index == _pageCount - 1;

    return Column(
      key: const ValueKey('onboarding'),
      children: [
        Expanded(
          child: PageView(
            controller: _controller,
            onPageChanged: (i) => setState(() => _index = i),
            children: [
              _OnboardPage(
                title: TextSpan(text: 'One Tap.\nImmediate Help.'),
                subtitle:
                    'Trigger an SOS alert and instantly share your location with the authorities',
                image: _Img.emergency,
                fallbackIcon: Icons.notifications_active,
                circleColor: AppColors.teal,
                blobColor: AppColors.gold,
                blobOnLeft: true,
                blobTop: 80,
                active: _index == 0,
              ),
              _OnboardPage(
                title: TextSpan(
                  text: 'Speak Up When\nSomething ',
                  children: [
                    TextSpan(
                      text: 'Feels Off',
                      style: TextStyle(color: AppColors.danger),
                    ),
                  ],
                ),
                subtitle:
                    'Snap, describe, and submit suspicious activity instantly',
                image: _Img.phone,
                fallbackIcon: Icons.add_location_alt,
                circleColor: AppColors.gold,
                blobColor: AppColors.teal,
                blobOnLeft: false,
                blobTop: 60,
                active: _index == 1,
                imageScale: 1.0, // make page 2's image bigger or smaller
              ),
              _FinalPage(),
            ],
          ),
        ),
        _BottomBar(
          index: _index,
          count: _pageCount,
          label: isLast ? 'Get Started' : 'Next',
          buttonColor: isLast ? AppColors.gold : AppColors.black,
          onPressed: _next,
        ),
      ],
    );
  }
}

// Landing Page 1: splash

class _SplashPage extends StatelessWidget {
  const _SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          SecureULogo(size: 170),
          SizedBox(height: 4),
          Text(
            'Stay Alert, Stay Safe',
            style: TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// Landing Pages 2 & 3: Onboarding

class _OnboardPage extends StatelessWidget {
  final InlineSpan title;
  final String subtitle;
  final String image;
  final IconData fallbackIcon;
  final Color circleColor;
  final Color blobColor;
  final bool blobOnLeft;
  final double blobTop;
  final bool active; // true while this page is on screen
  final double imageScale;

  const _OnboardPage({
    required this.title,
    required this.subtitle,
    required this.image,
    required this.fallbackIcon,
    required this.circleColor,
    required this.blobColor,
    required this.blobOnLeft,
    required this.blobTop,
    required this.active,
    this.imageScale = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final topInset = MediaQuery.of(context).padding.top;
    final circle = (size.width * 0.72).clamp(200.0, size.height * 0.40);

    return Stack(
      children: [
        // Decorative half-circle at the screen edge.
        Positioned(
          top: blobTop,
          left: blobOnLeft ? -50 : null,
          right: blobOnLeft ? null : -50,
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: blobColor,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(24, topInset + 24, 24, 50),
          child: Column(
            children: [
              // Small logo row at the top.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    _Img.logo,
                    height: 30,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.shield,
                      size: 36,
                      color: AppColors.teal,
                    ),
                  ),
                  const SizedBox(width: 0),
                  Transform.translate(
                    offset: const Offset(-6, 0),
                    child: const Text(
                      'SecuredU',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 60),
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    color: Colors.black,
                  ),
                  children: [title],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              const Spacer(),
              Container(
                width: circle,
                height: circle,
                padding: EdgeInsets.all(circle * 0.14),
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                // Every page's image pops in the same way when it appears.
                child: AnimatedScale(
                  scale: active ? 1.0 : 0.8,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: active ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: Transform.scale(
                      scale: imageScale,
                      child: Image.asset(
                        image,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          fallbackIcon,
                          size: circle * 0.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ],
    );
  }
}

// Landing Page 4: "Your Safety Starts Now"

class _FinalPage extends StatelessWidget {
  const _FinalPage();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bannerHeight = (size.height * 0.27).clamp(200.0, 280.0);

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.elliptical(size.width / 2, 70),
            bottomRight: Radius.elliptical(size.width / 2, 70),
          ),
          child: SizedBox(
            height: bannerHeight,
            width: double.infinity,
            child: Image.asset(
              _Img.header,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.high,
              errorBuilder: (context, error, stack) {
                return Container(
                  color: Colors.red,
                  padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
                  child: Text(
                    'ERROR: $error',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                );
              },
            ),
          ),
        ),
        const Spacer(),
        const SecureULogo(size: 150),
        const Spacer(),
        const Text(
          'Your Safety Starts Now',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.teal,
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            'SecuredU helps you report, document and respond instantly when it matters most',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.4),
          ),
        ),
        const Spacer(),
      ],
    );
  }
}

// Dots + Next / Get Started Button

class _BottomBar extends StatelessWidget {
  final int index;
  final int count;
  final String label;
  final Color buttonColor;
  final VoidCallback onPressed;

  const _BottomBar({
    required this.index,
    required this.count,
    required this.label,
    required this.buttonColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(count, (i) {
                final active = i == index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? Colors.black : Colors.black26,
                  ),
                );
              }),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(backgroundColor: buttonColor),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
